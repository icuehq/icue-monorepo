import { beforeEach, describe, expect, it } from 'vitest';
import { recordStats } from '../src/library/stats';
import { dayTimestamp, todayIST } from '../src/shared/dates';
import { clearFirestore, db } from './setup';

const BRANCH = 'orgs/8/zones/147/branches/427';
const today = todayIST();
const read = async (name: string) =>
  (await db().doc(`${BRANCH}/libraryStats/${name}`).get()).data();
const loan = (over: Record<string, unknown> = {}) => ({
  libraryId: 'main',
  personErpId: 7,
  status: 'active',
  dueDate: dayTimestamp('2999-01-01'),
  renewals: [],
  ...over,
});
const change = (before?: object, after?: object) => ({
  branchPath: BRANCH,
  docId: 'x',
  before,
  after,
});
const record = (collection: string, before?: object, after?: object) =>
  recordStats(collection, change(before, after));
/** New copies are counted by their acquisition record, once for all of them. */
const buy = (libraryId: string, quantity: number, catalogueId = 't1') =>
  record('libraryBooks', undefined, { catalogueId, libraryId, quantity });

describe('library analytics summary', () => {
  beforeEach(clearFirestore);

  it('issue, renew and return move the overall and the daily figures', async () => {
    const renewed = loan({ renewals: [{}], dueDate: dayTimestamp('2999-02-01') });
    await record('libraryLoans', undefined, loan());
    await record('libraryLoans', loan(), renewed);
    expect((await read('overall'))?.libraries.main.dueOn).toEqual({
      '2999-01-01': 0,
      '2999-02-01': 1,
    });
    await record('libraryLoans', renewed, { ...renewed, status: 'returned' });
    expect(await read('overall')).toMatchObject({
      loans: 1,
      returnedLoans: 1,
      activeLoans: 0,
      dueOn: { '2999-02-01': 0 },
      libraries: { main: { activeLoans: 0 } },
    });
    expect(await read(`day_${today}`)).toMatchObject({
      loansIssued: 1,
      loansRenewed: 1,
      loansReturned: 1,
      libraries: { main: { loansIssued: 1 } },
    });
  });

  it('fines track what is still owed', async () => {
    const fine = { libraryId: 'main', status: 'outstanding', amount: 50, outstanding: 50, paid: 0 };
    await record('libraryFines', undefined, fine);
    await record('libraryFines', fine, {
      ...fine,
      status: 'partially_paid',
      outstanding: 30,
      paid: 20,
      waived: 5,
    });
    expect((await read('overall'))?.libraries.main).toMatchObject({
      outstandingFines: 30,
      collectedFines: 20,
      waivedFines: 5,
    });
    expect(await read(`day_${today}`)).toMatchObject({ finesRaised: 50, finesCollected: 20 });
  });

  it('each day counts lost and damaged books apart', async () => {
    const incident = (type: string) => ({ type, libraryId: 'main' });
    await record('libraryIncidents', undefined, incident('lost'));
    await record('libraryIncidents', undefined, incident('damaged'));
    await record('libraryIncidents', undefined, incident('damaged'));
    expect(await read(`day_${today}`)).toMatchObject({
      booksLost: 1,
      booksDamaged: 2,
      libraries: { main: { booksLost: 1, booksDamaged: 2 } },
    });
  });

  it('every copy status lands in one figure that adds up to copies', async () => {
    await buy('main', 4, 'c');
    const copy = (status: string) => ({ libraryId: 'main', catalogueId: 'c', status });
    for (const status of ['issued', 'withdrawn', 'under_maintenance'])
      await record('libraryCopies', copy('available'), copy(status));
    expect(await read('overall')).toMatchObject({
      copies: 4,
      available: 1,
      issued: 1,
      outOfCirculation: 2,
    });
  });

  it('a library counts a title while it holds a copy of it', async () => {
    await db().doc(`${BRANCH}/libraryCatalogue/t1`).set({ title: 'A' });
    const copy = (libraryId: string) => ({ catalogueId: 't1', libraryId, status: 'available' });
    await buy('main', 2);
    await record('libraryCopies', copy('main'), copy('annex'));
    expect((await read('overall'))?.libraries).toMatchObject({
      main: { titles: 1, copies: 1 },
      annex: { titles: 1, copies: 1 },
    });
    await record('libraryCopies', copy('main'), copy('annex'));
    expect((await read('overall'))?.libraries.main.titles).toBe(0);
    expect((await db().doc(`${BRANCH}/libraryCatalogue/t1`).get()).data()?.holdings).toEqual({
      main: 0,
      annex: 2,
    });
    // `library.book.delete` takes deleted copies off the title itself, so their triggers leave it alone.
    await record('libraryCopies', copy('annex'), undefined);
    expect((await read('overall'))?.libraries.annex).toMatchObject({ titles: 1, copies: 1 });
    expect((await db().doc(`${BRANCH}/libraryCatalogue/t1`).get()).data()?.copyCount).toBe(2);
  });

  it('a deleted title leaves the branch and every library that held it, copies included', async () => {
    const title = { title: 'A' };
    await db().doc(`${BRANCH}/libraryCatalogue/t1`).set(title);
    await record('libraryCatalogue', undefined, title);
    const copy = (libraryId: string) => ({ catalogueId: 't1', libraryId, status: 'available' });
    await buy('main', 1);
    await buy('annex', 1);
    const held = (await db().doc(`${BRANCH}/libraryCatalogue/t1`).get()).data();
    // `library.book.delete` removes the title and its copies together; the copy triggers then find no title.
    await db().doc(`${BRANCH}/libraryCatalogue/t1`).delete();
    await record('libraryCatalogue', held, undefined);
    await record('libraryCopies', copy('main'), undefined);
    await record('libraryCopies', copy('annex'), undefined);
    expect(await read('overall')).toMatchObject({
      titles: 0,
      copies: 0,
      available: 0,
      libraries: { main: { titles: 0, copies: 0 }, annex: { titles: 0, copies: 0 } },
    });
  });

  it('a member counts as a borrower of each library once', async () => {
    await db().doc(`${BRANCH}/libraryMembers/7`).set({ memberType: 'STUDENT' });
    await record('libraryLoans', undefined, loan());
    await record('libraryLoans', undefined, loan());
    await record('libraryLoans', undefined, loan({ libraryId: 'annex' }));
    expect((await read('overall'))?.libraries).toMatchObject({
      main: { students: 1 },
      annex: { students: 1 },
    });
  });

  it('new copies count once from their acquisition record, not per copy', async () => {
    await db().doc(`${BRANCH}/libraryCatalogue/t1`).set({ title: 'A' });
    await buy('main', 3);
    await record('libraryCopies', undefined, {
      catalogueId: 't1',
      libraryId: 'main',
      status: 'available',
    });
    expect(await read('overall')).toMatchObject({
      copies: 3,
      available: 3,
      libraries: { main: { titles: 1 } },
    });
    expect((await db().doc(`${BRANCH}/libraryCatalogue/t1`).get()).data()).toMatchObject({
      holdings: { main: 3 },
      copyCount: 3,
      availableCopies: 3,
      libraryIds: ['main'],
    });
  });

  it('a branch-only write leaves every library figure alone', async () => {
    await record('libraryLoans', undefined, loan());
    await record('libraryCatalogue', undefined, { title: 'B' });
    await record('libraryMembers', undefined, { memberType: 'EMPLOYEE' });
    expect(await read('overall')).toMatchObject({
      titles: 1,
      teachers: 1,
      libraries: { main: { activeLoans: 1 } },
    });
  });
});

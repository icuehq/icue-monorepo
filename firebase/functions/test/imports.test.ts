import { Timestamp } from 'firebase-admin/firestore';
import { beforeEach, describe, expect, it } from 'vitest';
import { finishImport, finishStaleImports, STALE_IMPORT_MS } from '../src/library/imports';
import { isImportWrite } from '../src/shared/audit';
import { searchDb } from '../src/shared/searchMirror';
import { seedLibraryCategory, seedLibraryTitle } from './fixtures';
import { clearFirestore, db } from './setup';

const BRANCH = 'orgs/8/zones/147/branches/427';
const get = async (path: string) => (await db().doc(`${BRANCH}/${path}`).get()).data();
const stats = () => get('libraryStats/overall');

/** An import as the client leaves it: the record, its new titles and their copies, all tagged. */
async function seedImport(importId: string, createdAt = Timestamp.now()) {
  await db().doc(`${BRANCH}/libraryImports/${importId}`).set({
    fileName: 'books.xlsx',
    libraryId: 'main',
    status: 'running',
    createdBy: '4',
    createdAt,
  });
}
const seedCopies = async (importId: string, catalogueId: string, count: number, prefix: string) => {
  for (let index = 0; index < count; index++)
    await db()
      .doc(`${BRANCH}/libraryCopies/${prefix}${index}`)
      .set({ catalogueId, libraryId: 'main', status: 'available', importId });
};

describe('bulk book import', () => {
  let category: string;
  beforeEach(async () => {
    await clearFirestore();
    category = (await seedLibraryCategory({ name: 'General' })).id;
  });

  it('isImportWrite: an import create or the finish stamp, nothing else', () => {
    expect(isImportWrite(undefined, { importId: 'i1' })).toBe(true);
    expect(isImportWrite({ importId: 'i1' }, { importId: 'i1', title: 'New' })).toBe(false);
    expect(isImportWrite({ importId: 'i1' }, { importId: 'i1', importFinishedBy: 'i1' })).toBe(
      true,
    );
    expect(
      isImportWrite({ importFinishedBy: 'i1' }, { importFinishedBy: 'i1', title: 'Edit' }),
    ).toBe(false);
    expect(isImportWrite(undefined, { title: 'By hand' })).toBe(false);
  });

  it('counts titles, copies, holdings, search and one audit entry, once', async () => {
    await seedImport('i1');
    const created = (
      await seedLibraryTitle({
        title: 'Wings of Fire',
        authors: ['Kalam'],
        categoryId: category,
        importId: 'i1',
      })
    ).id;
    // An existing title in another library gets copies from the import.
    const existing = (
      await seedLibraryTitle({
        title: 'Godan',
        authors: ['Premchand'],
        categoryId: category,
        holdings: { junior: 2 },
        libraryIds: ['junior'],
        copyCount: 2,
        availableCopies: 2,
      })
    ).id;
    await seedCopies('i1', created, 3, 'A');
    await seedCopies('i1', existing, 2, 'B');

    expect(await finishImport(BRANCH, 'i1')).toEqual({ titlesCreated: 1, copiesAdded: 5 });

    expect(await stats()).toMatchObject({
      titles: 1,
      copies: 5,
      available: 5,
      libraries: { main: { copies: 5, available: 5, titles: 2 } },
    });
    expect(await get(`libraryCatalogue/${created}`)).toMatchObject({
      copyCount: 3,
      availableCopies: 3,
      holdings: { main: 3 },
      libraryIds: ['main'],
      importFinishedBy: 'i1',
    });
    expect(await get(`libraryCatalogue/${existing}`)).toMatchObject({
      copyCount: 4,
      holdings: { junior: 2, main: 2 },
    });
    expect((await get(`libraryCatalogue/${existing}`))?.libraryIds.sort()).toEqual([
      'junior',
      'main',
    ]);
    const mirrored = (await searchDb().doc(`${BRANCH}/libraryCatalogue/${created}`).get()).data();
    expect(mirrored).toMatchObject({ title: 'Wings of Fire', copyCount: 3 });
    expect(await get('libraryImports/i1')).toMatchObject({
      status: 'done',
      titlesCreated: 1,
      copiesAdded: 5,
    });
    const logs = await db().collection(`${BRANCH}/auditLogs`).get();
    expect(logs.docs.map((log) => log.data())).toEqual([
      expect.objectContaining({
        actor: '4',
        action: 'libraryBook.import',
        documentPath: 'libraryImports/i1',
        after: { fileName: 'books.xlsx', libraryId: 'main', titlesCreated: 1, copiesAdded: 5 },
      }),
    ]);

    // Finished: a second call changes nothing.
    expect(await finishImport(BRANCH, 'i1')).toEqual({ titlesCreated: 1, copiesAdded: 5 });
    expect((await stats())?.copies).toBe(5);
  });

  it('resumes after a failure without counting a title twice', async () => {
    await seedImport('i2');
    const first = (
      await seedLibraryTitle({ title: 'One', authors: ['A'], categoryId: category, importId: 'i2' })
    ).id;
    await seedCopies('i2', first, 2, 'C');
    await finishImport(BRANCH, 'i2');
    // As if the run stopped before the end: the title is counted, the import still running.
    await db().doc(`${BRANCH}/libraryImports/i2`).update({ status: 'running' });
    const second = (
      await seedLibraryTitle({ title: 'Two', authors: ['B'], categoryId: category, importId: 'i2' })
    ).id;
    await seedCopies('i2', second, 1, 'D');

    expect(await finishImport(BRANCH, 'i2')).toEqual({ titlesCreated: 2, copiesAdded: 3 });
    expect(await stats()).toMatchObject({ titles: 2, copies: 3 });
    expect((await get(`libraryCatalogue/${first}`))?.copyCount).toBe(2);
  });

  it('the daily job finishes imports left running for hours, not fresh ones', async () => {
    await seedImport('old', Timestamp.fromMillis(Date.now() - STALE_IMPORT_MS - 1000));
    await seedImport('new');
    await finishStaleImports(BRANCH);
    expect((await get('libraryImports/old'))?.status).toBe('done');
    expect((await get('libraryImports/new'))?.status).toBe('running');
  });
});

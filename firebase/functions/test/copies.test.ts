import { beforeEach, describe, expect, it } from 'vitest';
import { copies } from '../src/library/copies';
import { runCallable, type CallableDef } from '../src/shared/callable';
import { seedLibrary, seedLibraryCategory, seedLibraryTitle } from './fixtures';
import { clearFirestore, db } from './setup';

const BRANCH = 'orgs/8/zones/147/branches/427';
let requestSequence = 0;

const run = (
  definition: CallableDef<any, any>,
  data: Record<string, unknown>,
  uid = '1',
  roleIds: number[] = [4],
) =>
  runCallable(
    definition,
    { uid, token: { orgId: 8, zoneId: 147, branchId: 427, personType: 'staff', roleIds } },
    { requestId: `req-${String(++requestSequence).padStart(6, '0')}`, ...data },
  );
const get = async (path: string) => (await db().doc(`${BRANCH}/${path}`).get()).data();
const count = async (collection: string) =>
  (await db().collection(`${BRANCH}/${collection}`).get()).size;

describe('library book delete', () => {
  let title: string, mainLibrary: string, secondLibrary: string;
  let barcodeSequence = 0;
  /** Copies as `LibraryWrites.addCopies` writes them (client side, so seeded here). */
  const buy = async ({ quantity = 1, libraryId = mainLibrary } = {}) => {
    const book = db().collection(`${BRANCH}/libraryBooks`).doc();
    const barcodes = Array.from(
      { length: quantity },
      () => `ACC-${String(++barcodeSequence).padStart(6, '0')}`,
    );
    for (const barcode of barcodes)
      await db().doc(`${BRANCH}/libraryCopies/${barcode}`).set({
        catalogueId: title,
        libraryId,
        barcode,
        bookId: book.id,
        status: 'available',
        activeLoanId: null,
      });
    await book.set({ catalogueId: title, libraryId, quantity, barcodes });
  };

  beforeEach(async () => {
    await clearFirestore();
    barcodeSequence = 0;
    await db().doc(`${BRANCH}/userAccess/1`).set({});
    const category = (await seedLibraryCategory({ name: 'General' })).id;
    title = (
      await seedLibraryTitle({
        title: 'Wings of Fire',
        authors: ['Kalam'],
        categoryId: category,
      })
    ).id;
    mainLibrary = (await seedLibrary({ name: 'Main' })).id;
    secondLibrary = (await seedLibrary({ name: 'Junior' })).id;
  });

  describe('deleteBook', () => {
    const remove = (uid = '1', roleIds: number[] = [4], libraryId?: string) =>
      run(copies.deleteBook, { catalogueId: title, libraryId }, uid, roleIds);
    const keyPath = 'uniqueKeys/libraryTitle_bib%3Awings%20of%20fire';

    beforeEach(async () => {
      await db()
        .doc(`${BRANCH}/libraryCatalogue/${title}`)
        .update({ identityKey: 'bib:wings of fire' });
      await db()
        .doc(`${BRANCH}/${keyPath}`)
        .set({
          keyType: 'libraryTitle',
          value: 'bib:wings of fire',
          documentPath: `libraryCatalogue/${title}`,
        });
    });

    it('deletes a never-borrowed title with its copies, acquisitions and title key, and audits it', async () => {
      await buy({ quantity: 2 });
      await buy({ quantity: 1, libraryId: secondLibrary });
      expect(await remove()).toEqual({ copiesDeleted: 3 });
      expect(await get(`libraryCatalogue/${title}`)).toBeUndefined();
      expect(await count('libraryCopies')).toBe(0);
      expect(await count('libraryBooks')).toBe(0);
      expect(await get(keyPath)).toBeUndefined();
      const logs = await db()
        .collection(`${BRANCH}/auditLogs`)
        .where('action', '==', 'libraryCatalogue.delete')
        .get();
      expect(logs.docs[0].data()).toMatchObject({
        actor: '1',
        before: { title: 'Wings of Fire', barcodes: ['ACC-000001', 'ACC-000002', 'ACC-000003'] },
      });
      await expect(remove()).rejects.toMatchObject({ code: 'not-found' });
    });

    it.each(['libraryLoans', 'libraryIncidents', 'libraryFines'])(
      'refuses a title with %s and keeps everything',
      async (collection) => {
        await buy({ quantity: 1 });
        await db().collection(`${BRANCH}/${collection}`).add({ catalogueId: title });
        await expect(remove()).rejects.toMatchObject({
          code: 'failed-precondition',
          message: expect.stringContaining('Mark it inactive instead'),
        });
        expect(await get(`libraryCatalogue/${title}`)).toBeDefined();
        expect(await count('libraryCopies')).toBe(1);
        expect(await get(keyPath)).toBeDefined();
      },
    );

    it('refuses a title while the import that added its copies is unfinished', async () => {
      await db().doc(`${BRANCH}/libraryImports/i1`).set({ status: 'running' });
      await buy({ quantity: 1 });
      await db().doc(`${BRANCH}/libraryCopies/ACC-000001`).update({ importId: 'i1' });
      await expect(remove()).rejects.toMatchObject({
        code: 'failed-precondition',
        message: expect.stringContaining('Finish the import'),
      });
      await db().doc(`${BRANCH}/libraryImports/i1`).update({ status: 'done' });
      expect(await remove()).toEqual({ copiesDeleted: 1 });
    });

    it('refuses a title with a copy out on loan', async () => {
      await buy({ quantity: 1 });
      await db().doc(`${BRANCH}/libraryCopies/ACC-000001`).update({ status: 'issued' });
      await expect(remove()).rejects.toMatchObject({ code: 'failed-precondition' });
    });

    it('a librarian deletes only titles whose copies are all in their libraries', async () => {
      await db().doc(`${BRANCH}/userAccess/4301`).set({});
      await db().doc(`${BRANCH}/libraries/${mainLibrary}`).update({ librarianId: '4301' });
      await db().doc(`${BRANCH}/libraries/${secondLibrary}`).update({ librarianId: '4302' });
      // No copies: only the librarian who added it.
      await expect(remove('4301', [43])).rejects.toMatchObject({ code: 'permission-denied' });
      await buy({ quantity: 1 });
      await buy({ quantity: 1, libraryId: secondLibrary });
      await expect(remove('4301', [43])).rejects.toMatchObject({ code: 'permission-denied' });
      await db().doc(`${BRANCH}/libraryCopies/ACC-000002`).delete();
      expect(await remove('4301', [43])).toEqual({ copiesDeleted: 1 });
    });

    describe('from one library', () => {
      beforeEach(async () => {
        await buy({ quantity: 2 });
        await buy({ quantity: 1, libraryId: secondLibrary });
        await db()
          .doc(`${BRANCH}/libraryCatalogue/${title}`)
          .update({
            holdings: { [mainLibrary]: 2, [secondLibrary]: 1 },
            libraryIds: [mainLibrary, secondLibrary],
            copyCount: 3,
            availableCopies: 3,
          });
      });

      it('deletes only its copies and keeps the title', async () => {
        expect(await remove('1', [4], mainLibrary)).toEqual({ copiesDeleted: 2 });
        expect(await get(`libraryCatalogue/${title}`)).toMatchObject({
          libraryIds: [secondLibrary],
          copyCount: 1,
          availableCopies: 1,
        });
        expect(await get(keyPath)).toBeDefined();
        expect(await get('libraryCopies/ACC-000003')).toBeDefined();
        expect(await count('libraryCopies')).toBe(1);
        expect(await count('libraryBooks')).toBe(1);
        expect((await get('libraryStats/overall'))?.libraries).toEqual({
          [mainLibrary]: { titles: -1 },
        });
        await expect(remove('1', [4], mainLibrary)).rejects.toMatchObject({
          code: 'failed-precondition',
        });
      });

      it('keeps an acquisition record while one of its copies is in another library', async () => {
        await db().doc(`${BRANCH}/libraryCopies/ACC-000001`).update({ libraryId: secondLibrary });
        expect(await remove('1', [4], mainLibrary)).toEqual({ copiesDeleted: 1 });
        expect(await count('libraryBooks')).toBe(2);
      });

      it("is refused only by that library's own borrowing history", async () => {
        await db()
          .collection(`${BRANCH}/libraryLoans`)
          .add({ catalogueId: title, barcode: 'ACC-000003' });
        await expect(remove('1', [4], secondLibrary)).rejects.toMatchObject({
          code: 'failed-precondition',
          message: expect.stringContaining('borrowing history'),
        });
        expect(await remove('1', [4], mainLibrary)).toEqual({ copiesDeleted: 2 });
      });

      it('a librarian can delete from their own library only', async () => {
        await db().doc(`${BRANCH}/userAccess/4301`).set({});
        await db().doc(`${BRANCH}/libraries/${mainLibrary}`).update({ librarianId: '4301' });
        await expect(remove('4301', [43], secondLibrary)).rejects.toMatchObject({
          code: 'permission-denied',
        });
        expect(await remove('4301', [43], mainLibrary)).toEqual({ copiesDeleted: 2 });
      });
    });
  });
});

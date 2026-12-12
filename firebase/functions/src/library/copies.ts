import { type Query } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { Collections, CopyStatus, LibraryImportStatus } from '../shared/contracts';
import { uniqueKeyId } from '../shared/keys';
import { defineCallable, failed, id } from '../shared/masters';
import { chunks, IN_LIMIT } from '../shared/outbox';
import { holdingsUpdate, Tally } from './stats';

/** Most copies plus acquisition records one delete removes, under Firestore's 500 writes per transaction. */
const MAX_DELETED = 450;

export const copies = {
  /**
   * Deletes a title that was added by mistake, with its copies, acquisition records and title key. With
   * `libraryId`, deletes only its copies in that library and keeps the title.
   * Only while nothing has happened to what it deletes: no copy was ever issued and there are no fines or
   * incidents; otherwise the librarian marks the title inactive (or the copies withdrawn). A librarian may
   * delete only copies in their own libraries (a title with no copies: only if they added it). The copy and
   * catalogue triggers update the analytics summary and the search mirror; the audit entry is written here,
   * since a deleted document carries no `lastWrite`.
   */
  deleteBook: defineCallable({
    name: 'library.book.delete',
    input: z.object({ catalogueId: id, libraryId: id.optional() }),
    handler: async (context, i) => {
      const titleRef = context.doc(`libraryCatalogue/${i.catalogueId}`);
      const ofTitle = (collection: string) =>
        context.coll(collection).where('catalogueId', '==', i.catalogueId);
      const [titleSnapshot, copySnapshots, bookSnapshots] = await Promise.all([
        context.transaction.get(titleRef),
        context.transaction.get(ofTitle('libraryCopies')),
        context.transaction.get(ofTitle('libraryBooks')),
      ]);
      if (!titleSnapshot.exists)
        throw new HttpsError('not-found', 'This book is no longer in the catalogue.');
      const title = titleSnapshot.data()!;
      const deleted = copySnapshots.docs.filter(
        (copy) => !i.libraryId || copy.data().libraryId === i.libraryId,
      );
      const barcodes = deleted.map((copy) => copy.id);
      if (i.libraryId && !deleted.length)
        throw failed('This book has no copies in that library. Refresh the page and try again.');
      // Copies can move between libraries, so an acquisition record goes only once none of its copies is left.
      const kept = new Set(
        copySnapshots.docs.map((copy) => copy.id).filter((barcode) => !barcodes.includes(barcode)),
      );
      const deletedBooks = bookSnapshots.docs.filter(
        (book) =>
          !i.libraryId || !(book.data().barcodes as string[]).some((barcode) => kept.has(barcode)),
      );
      if (deleted.length + deletedBooks.length > MAX_DELETED)
        throw failed(
          i.libraryId
            ? 'This book has too many copies in that library to delete at once. Mark the copies withdrawn instead.'
            : 'This book has too many copies and purchase records to delete at once. Mark it inactive instead.',
        );

      // One library's history is looked up by copy, since a copy may have been borrowed before it moved there.
      const history = (collection: string): Query[] =>
        i.libraryId
          ? chunks(barcodes, IN_LIMIT).map((part) =>
              context.coll(collection).where('barcode', 'in', part),
            )
          : [ofTitle(collection)];
      const records = await Promise.all(
        ['libraryLoans', 'libraryIncidents', 'libraryFines']
          .flatMap(history)
          .map((query) => context.transaction.get(query.limit(1))),
      );
      const copiesOut = deleted.some(
        (copy) => copy.data().status === CopyStatus.issued || copy.data().activeLoanId,
      );
      if (copiesOut || records.some((snapshot) => !snapshot.empty))
        throw failed(
          i.libraryId
            ? 'Copies in that library have borrowing history, so they cannot be deleted. Mark them withdrawn instead.'
            : 'This book has borrowing history, so it cannot be deleted. Mark it inactive instead.',
        );
      // An unfinished import's titles and copies are not in the figures yet, so their delete triggers would take
      // off what was never added.
      const importIds = [
        ...new Set(
          [title, ...deleted.map((copy) => copy.data())]
            .map((document) => document.importId as string | undefined)
            .filter((importId): importId is string => !!importId),
        ),
      ];
      const imports = importIds.length
        ? await context.transaction.getAll(
            ...importIds.map((importId) =>
              context.doc(`${Collections.libraryImports}/${importId}`),
            ),
          )
        : [];
      if (imports.some((record) => record.data()?.status === LibraryImportStatus.running))
        throw failed(
          'This book is part of an import that has not finished. Finish the import on the Import books page, then delete it.',
        );

      if (context.assignedLibrariesOnly) {
        const libraryIds = [...new Set(deleted.map((copy) => String(copy.data().libraryId)))];
        const libraries = libraryIds.length
          ? await context.transaction.getAll(
              ...libraryIds.map((libraryId) => context.doc(`libraries/${libraryId}`)),
            )
          : [];
        if (libraries.some((library) => library.data()?.librarianId !== context.uid))
          throw new HttpsError(
            'permission-denied',
            'This book has copies in a library you do not manage. Ask an administrator to delete it.',
          );
        if (!libraryIds.length && title.createdBy !== context.uid)
          throw new HttpsError(
            'permission-denied',
            'Only an administrator or the librarian who added this book can delete it.',
          );
      }

      if (i.libraryId) {
        const overall = new Tally();
        context.update(
          titleRef,
          holdingsUpdate(
            title,
            {
              libraries: [[i.libraryId, -deleted.length]],
              copies: -deleted.length,
              available: -deleted.filter((copy) => copy.data().status === CopyStatus.available)
                .length,
            },
            overall,
          ),
        );
        if (!overall.empty)
          context.set(context.doc('libraryStats/overall'), overall.toIncrements(), { merge: true });
        for (const document of [...deleted, ...deletedBooks]) context.delete(document.ref);
        context.audit({
          action: 'libraryCatalogue.deleteCopies',
          documentPath: titleRef.path,
          before: { title: title.title ?? null, libraryId: i.libraryId, barcodes },
        });
        return { copiesDeleted: barcodes.length };
      }

      const keyRef =
        typeof title.identityKey === 'string'
          ? context.doc(`uniqueKeys/${uniqueKeyId('libraryTitle', title.identityKey)}`)
          : undefined;
      const key = keyRef ? await context.transaction.get(keyRef) : undefined;
      if (
        key?.exists &&
        String(key.data()!.documentPath).endsWith(`libraryCatalogue/${i.catalogueId}`)
      )
        context.delete(key.ref);

      for (const document of [...deleted, ...deletedBooks]) context.delete(document.ref);
      context.delete(titleRef);
      context.audit({
        action: 'libraryCatalogue.delete',
        documentPath: titleRef.path,
        before: {
          title: title.title ?? null,
          authors: title.authors ?? [],
          identityKey: title.identityKey ?? null,
          barcodes,
        },
      });
      return { copiesDeleted: barcodes.length };
    },
  }),
};

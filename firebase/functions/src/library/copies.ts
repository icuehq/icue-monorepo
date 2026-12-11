import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { Collections, CopyStatus, LibraryImportStatus } from '../shared/contracts';
import { uniqueKeyId } from '../shared/keys';
import { defineCallable, failed, id } from '../shared/masters';

/** Most copies plus acquisition records one delete removes, under Firestore's 500 writes per transaction. */
const MAX_DELETED = 450;

export const copies = {
  /**
   * Deletes a title that was added by mistake, with its copies, acquisition records and title key.
   * Only while nothing has happened to it: no copy was ever issued and it has no fines or incidents;
   * otherwise the librarian marks it inactive. A librarian may delete only a title whose copies are all
   * in their libraries (one with no copies: only if they added it). The copy and catalogue triggers
   * update the analytics summary and the search mirror; the audit entry is written here, since a
   * deleted document carries no `lastWrite`.
   */
  deleteBook: defineCallable({
    name: 'library.book.delete',
    input: z.object({ catalogueId: id }),
    handler: async (context, i) => {
      const titleRef = context.doc(`libraryCatalogue/${i.catalogueId}`);
      const has = (collection: string) =>
        context.transaction
          .get(context.coll(collection).where('catalogueId', '==', i.catalogueId).limit(1))
          .then((snapshot) => !snapshot.empty);
      const [titleSnapshot, copySnapshots, bookSnapshots, loaned, incidents, fines] =
        await Promise.all([
          context.transaction.get(titleRef),
          context.transaction.get(
            context.coll('libraryCopies').where('catalogueId', '==', i.catalogueId),
          ),
          context.transaction.get(
            context.coll('libraryBooks').where('catalogueId', '==', i.catalogueId),
          ),
          has('libraryLoans'),
          has('libraryIncidents'),
          has('libraryFines'),
        ]);
      if (!titleSnapshot.exists)
        throw new HttpsError('not-found', 'This book is no longer in the catalogue.');
      const title = titleSnapshot.data()!;
      const copiesOut = copySnapshots.docs.some(
        (copy) => copy.data().status === CopyStatus.issued || copy.data().activeLoanId,
      );
      if (loaned || incidents || fines || copiesOut)
        throw failed(
          'This book has borrowing history, so it cannot be deleted. Mark it inactive instead.',
        );
      // An unfinished import's titles and copies are not in the figures yet, so their delete triggers would take
      // off what was never added.
      const importIds = [
        ...new Set(
          [title, ...copySnapshots.docs.map((copy) => copy.data())]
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
      if (copySnapshots.size + bookSnapshots.size > MAX_DELETED)
        throw failed(
          'This book has too many copies and purchase records to delete at once. Mark it inactive instead.',
        );

      if (context.assignedLibrariesOnly) {
        const libraryIds = [
          ...new Set(copySnapshots.docs.map((copy) => String(copy.data().libraryId))),
        ];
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

      const barcodes = copySnapshots.docs.map((copy) => copy.id);
      for (const document of [...copySnapshots.docs, ...bookSnapshots.docs])
        context.delete(document.ref);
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

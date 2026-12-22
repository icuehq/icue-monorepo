import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { signedInStaff } from '../shared/callable';
import { Collections, LibraryImportStatus } from '../shared/contracts';
import { invalidInput, logged } from '../shared/errors';
import { serverTimestamp } from '../shared/firestore';
import { searchDb } from '../shared/searchMirror';
import { accessionNumbersByTitle, projectCatalogue } from './search';
import { holdingsUpdate, Tally } from './stats';

/**
 * Bulk book import (`libraryImports`). The client writes the titles, copies and acquisition records, each
 * carrying `importId`; the per-document triggers skip them (`isImportWrite`). [finishImport] then does once
 * what those triggers would have done per document: title counts and holdings, the Overview figures, the
 * search mirror, and a single audit entry for the whole import.
 */

/** Titles updated in one transaction: their updates, the summary and the import record stay under 500 writes. */
const CHUNK = 200;
/** Search entries read and written per round; the most one `in` query of their copies takes. */
const SEARCH_CHUNK = 30;
/** An import still running after this long was left by its browser; the daily job finishes it. */
export const STALE_IMPORT_MS = 6 * 60 * 60 * 1000;

export interface ImportTotals {
  titlesCreated: number;
  copiesAdded: number;
}

/**
 * Counts an import's titles and copies once. Safe to run again after a failure: a title already counted
 * carries `importFinishedBy` = this import and is skipped.
 * Every imported copy is counted as created `available` in the import's library; the copy triggers already
 * moved any that changed since.
 * shortcut: a copy deleted before the finish step is not found here, so its delete (counted by its trigger)
 * leaves the figures one lower; run `scripts/recompute-stats.ts` if that is ever seen.
 */
export async function finishImport(branchPath: string, importId: string): Promise<ImportTotals> {
  const db = getFirestore();
  const importRef = db.doc(`${branchPath}/${Collections.libraryImports}/${importId}`);
  const record = (await importRef.get()).data();
  if (!record) throw new HttpsError('not-found', 'This import was not found.');
  if (record.status === LibraryImportStatus.done) return totalsOf(record);
  const libraryId = record.libraryId as string;

  const [copies, created] = await Promise.all([
    db
      .collection(`${branchPath}/${Collections.libraryCopies}`)
      .where('importId', '==', importId)
      .select('catalogueId')
      .get(),
    db
      .collection(`${branchPath}/${Collections.libraryCatalogue}`)
      .where('importId', '==', importId)
      .select()
      .get(),
  ]);
  const copiesPerTitle = new Map<string, number>();
  for (const copy of copies.docs) {
    const catalogueId = copy.get('catalogueId') as string;
    copiesPerTitle.set(catalogueId, (copiesPerTitle.get(catalogueId) ?? 0) + 1);
  }
  const createdIds = new Set(created.docs.map((title) => title.id));
  const titleIds = [...new Set([...copiesPerTitle.keys(), ...createdIds])];
  const titleRef = (id: string) => db.doc(`${branchPath}/${Collections.libraryCatalogue}/${id}`);

  for (let start = 0; start < titleIds.length; start += CHUNK) {
    const ids = titleIds.slice(start, start + CHUNK);
    await db.runTransaction(async (transaction) => {
      const titles = await transaction.getAll(...ids.map(titleRef));
      // Fresh tallies on every attempt: a retried transaction must not add twice.
      const overall = new Tally();
      const totals: ImportTotals = { titlesCreated: 0, copiesAdded: 0 };
      for (const title of titles) {
        if (!title.exists || title.get('importFinishedBy') === importId) continue;
        const count = copiesPerTitle.get(title.id) ?? 0;
        if (createdIds.has(title.id)) {
          overall.add('titles', 1);
          totals.titlesCreated++;
        }
        overall.add('copies', count, libraryId);
        overall.add('available', count, libraryId);
        totals.copiesAdded += count;
        const move = {
          libraries: count ? ([[libraryId, count]] as [string, number][]) : [],
          copies: count,
          available: count,
        };
        transaction.update(title.ref, {
          ...holdingsUpdate(title.data(), move, overall),
          importFinishedBy: importId,
        });
      }
      if (!overall.empty)
        transaction.set(
          db.doc(`${branchPath}/${Collections.libraryStats}/overall`),
          overall.toIncrements(),
          { merge: true },
        );
      transaction.update(importRef, {
        titlesCreated: FieldValue.increment(totals.titlesCreated),
        copiesAdded: FieldValue.increment(totals.copiesAdded),
      });
    });
  }

  // The search mirror of every title the import created or added copies to, in bulk.
  const search = searchDb().bulkWriter();
  const written: Promise<unknown>[] = [];
  for (let start = 0; start < titleIds.length; start += SEARCH_CHUNK) {
    const ids = titleIds.slice(start, start + SEARCH_CHUNK);
    const [titles, numbers] = await Promise.all([
      db.getAll(...ids.map(titleRef)),
      accessionNumbersByTitle(branchPath, ids),
    ]);
    for (const title of titles) {
      if (!title.exists) continue;
      written.push(
        search.set(searchDb().doc(`${branchPath}/${Collections.libraryCatalogue}/${title.id}`), {
          ...projectCatalogue(title.data()!, numbers.get(title.id)),
          srcUpdatedAt: title.updateTime,
        }),
      );
    }
  }
  // A write that fails after the writer's retries fails the finish step, so the import stays running and is retried.
  await Promise.all([...written, search.close()]);

  const finished = (await importRef.get()).data()!;
  const totals = totalsOf(finished);
  const batch = db.batch();
  // One audit entry for the whole import; its fixed ID keeps a rerun from logging twice.
  batch.set(db.doc(`${branchPath}/auditLogs/libraryImport_${importId}`), {
    actor: finished.createdBy,
    action: 'libraryBook.import',
    documentPath: `${Collections.libraryImports}/${importId}`,
    before: null,
    after: { fileName: finished.fileName, libraryId, ...totals },
    reason: null,
    performedAt: serverTimestamp(),
  });
  batch.update(importRef, { status: LibraryImportStatus.done, finishedAt: serverTimestamp() });
  await batch.commit();
  return totals;
}

const totalsOf = (record: FirebaseFirestore.DocumentData): ImportTotals => ({
  titlesCreated: (record.titlesCreated as number | undefined) ?? 0,
  copiesAdded: (record.copiesAdded as number | undefined) ?? 0,
});

/** Finishes imports whose browser left them running (daily job). */
export async function finishStaleImports(branchPath: string, now = Date.now()): Promise<void> {
  const running = await getFirestore()
    .collection(`${branchPath}/${Collections.libraryImports}`)
    .where('status', '==', LibraryImportStatus.running)
    .get();
  for (const record of running.docs) {
    const createdAt = record.get('createdAt') as FirebaseFirestore.Timestamp | undefined;
    if (createdAt && now - createdAt.toMillis() >= STALE_IMPORT_MS)
      await finishImport(branchPath, record.id);
  }
}

/**
 * `library.import.finish`: run by the import page when its last title is written, or from the list of
 * unfinished imports. A librarian may finish only their own imports. Outside the transactional callable
 * pipeline because a large import takes minutes and many transactions; reruns are safe (see [finishImport]).
 */
export const finish = onCall({ timeoutSeconds: 3600, memory: '1GiB' }, (request) =>
  logged('library.import.finish', { uid: request.auth?.uid }, async () => {
    const { uid, branchPath, roleIds } = signedInStaff(request.auth);
    const parsed = z.object({ importId: z.string().min(1).max(100) }).safeParse(request.data);
    if (!parsed.success) throw invalidInput(parsed.error);
    const { importId } = parsed.data;
    const record = (
      await getFirestore().doc(`${branchPath}/${Collections.libraryImports}/${importId}`).get()
    ).data();
    if (!record) throw new HttpsError('not-found', 'This import was not found.');
    const assignedLibrariesOnly = roleIds.includes(43) && !roleIds.includes(4);
    if (assignedLibrariesOnly && record.createdBy !== uid)
      throw new HttpsError(
        'permission-denied',
        'Only an administrator or the librarian who ran this import can finish it.',
      );
    return finishImport(branchPath, importId);
  }),
);

import { type DocumentData, getFirestore, type Timestamp } from 'firebase-admin/firestore';
import {
  onDocumentDeleted,
  onDocumentUpdated,
  onDocumentWritten,
} from 'firebase-functions/v2/firestore';
import { BRANCH_TRIGGER, branchPathOf } from './branch';
import { serverTimestamp } from './firestore';

const IGNORED = ['lastWrite', 'updatedAt'];

/** What an audited write changed, as the extra handlers of [auditClientWrites] receive it. */
export interface Change {
  branchPath: string;
  docId: string;
  before: DocumentData | undefined;
  after: DocumentData | undefined;
  /** When the write happened (the document's update time); the search mirror ignores older deliveries by it. */
  changedAt?: Timestamp;
}

/** Only the fields that differ between [before] and [after] (all of [after] for a create). */
function changedFields(before: DocumentData | undefined, after: DocumentData) {
  const keys = Object.keys(after).filter((key) => !IGNORED.includes(key));
  const differs = (key: string) => JSON.stringify(before?.[key]) !== JSON.stringify(after[key]);
  const changed = before ? keys.filter(differs) : keys;
  const pick = (source: DocumentData | undefined) =>
    source ? Object.fromEntries(changed.map((key) => [key, source[key] ?? null])) : null;
  return { before: pick(before), after: pick(after) };
}

/** Collections a bulk book import writes (`libraryImports`); their triggers leave the import's own writes to `library.import.finish`. */
const IMPORTED = ['libraryCatalogue', 'libraryCopies', 'libraryBooks'];

/**
 * A bulk import's own write: created with `importId`, or the finish step stamping a new `importFinishedBy`.
 * `firestore.rules` keeps both fields away from ordinary client writes, so nothing else can skip the audit.
 */
export const isImportWrite = (before: DocumentData | undefined, after: DocumentData | undefined) =>
  (!before && !!after?.importId) ||
  (!!after?.importFinishedBy && after.importFinishedBy !== before?.importFinishedBy);

/**
 * Audit log for client writes (no callable): every such write stamps `lastWrite` {by, action, reason, at}
 * (enforced by `firestore.rules`). A write that leaves the stamp alone (a callable's, say) is not logged here.
 * The event ID is the log's ID, so a redelivered event cannot log twice.
 * One trigger per collection also runs its [extras] (member notices, analytics summary, search mirror), so a write is billed one invocation, not several.
 */
export const auditClientWrites = (collection: string, ...extras: Extra[]) =>
  onDocumentWritten(`${BRANCH_TRIGGER}/${collection}/{docId}`, (event) =>
    handle(collection, extras, event.id, event.params, {
      before: event.data?.before.data(),
      after: event.data?.after.data(),
      changedAt: event.data?.after.updateTime,
    }),
  );

/**
 * [auditClientWrites] for a collection whose creates need nothing (`libraryCopies`: new copies are counted by their
 * acquisition record and carry no `lastWrite`): two triggers, for updates and deletes, so creating a document starts
 * no function at all. Export both.
 */
export const auditClientChanges = (collection: string, ...extras: Extra[]) => ({
  updated: onDocumentUpdated(`${BRANCH_TRIGGER}/${collection}/{docId}`, (event) =>
    handle(collection, extras, event.id, event.params, {
      before: event.data?.before.data(),
      after: event.data?.after.data(),
      changedAt: event.data?.after.updateTime,
    }),
  ),
  deleted: onDocumentDeleted(`${BRANCH_TRIGGER}/${collection}/{docId}`, (event) =>
    handle(collection, extras, event.id, event.params, {
      before: event.data?.data(),
      after: undefined,
    }),
  ),
});

type Extra = (change: Change) => Promise<void>;

async function handle(
  collection: string,
  extras: Extra[],
  eventId: string,
  params: Record<string, string>,
  { before, after, changedAt }: Pick<Change, 'before' | 'after' | 'changedAt'>,
) {
  const branchPath = branchPathOf(params);
  const { docId } = params;
  // A bulk import's own writes skip everything below (audit, stats, search); library.import.finish does it once.
  if (IMPORTED.includes(collection) && isImportWrite(before, after)) return;
  await Promise.all([
    audit(collection, eventId, branchPath, docId, before, after),
    ...extras.map((extra) => extra({ branchPath, docId, before, after, changedAt })),
  ]);
}

async function audit(
  collection: string,
  eventId: string,
  branchPath: string,
  docId: string,
  before: DocumentData | undefined,
  after: DocumentData | undefined,
) {
  const mark = after?.lastWrite;
  if (!after || !mark || before?.lastWrite?.at?.isEqual(mark.at)) return;
  await getFirestore()
    .doc(`${branchPath}/auditLogs/${eventId}`)
    .set({
      actor: mark.by,
      action: mark.action,
      documentPath: `${collection}/${docId}`,
      ...changedFields(before, after),
      reason: mark.reason ?? null,
      performedAt: serverTimestamp(),
    });
}

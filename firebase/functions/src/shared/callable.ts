import {
  getFirestore,
  type DocumentReference,
  type SetOptions,
  Timestamp,
  type Transaction,
} from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { branchPath, claimsBranch } from './branch';
import { invalidInput, logged } from './errors';
import { serverTimestamp } from './firestore';

export interface TokenClaims {
  orgId?: unknown;
  zoneId?: unknown;
  branchId?: unknown;
  personType?: unknown;
  [key: string]: unknown;
}
export interface UserAccess {
  personErpId?: number;
}

/** Per-call context. Read through `tx`; write only through `set`/`update` so all
 * writes run after all reads (Firestore transactions require it). */
export class CallableContext {
  private readonly writes: ((transaction: Transaction) => void)[] = [];

  constructor(
    readonly transaction: Transaction,
    readonly branchPath: string,
    readonly uid: string,
    readonly access: UserAccess,
    /** Node roles from the caller's token (`roleIds` claim). */
    readonly roleIds: number[] = [],
  ) {}

  /** A librarian (Node role 43) who is not a branch admin (role 4): works only in their assigned libraries, as `assignedOnly()` in `firestore.rules`. */
  get assignedLibrariesOnly(): boolean {
    return this.roleIds.includes(43) && !this.roleIds.includes(4);
  }

  /** A store manager (Node role 44) who is not a branch admin: works only in their assigned stores, as `storeOnly()` in `firestore.rules`. */
  get assignedStoresOnly(): boolean {
    return this.roleIds.includes(44) && !this.roleIds.includes(4);
  }

  /** `<branch>/<path>` */
  doc(path: string): DocumentReference {
    return getFirestore().doc(`${this.branchPath}/${path}`);
  }

  /** `<branch>/<path>` collection, for queries. */
  coll(path: string) {
    return getFirestore().collection(`${this.branchPath}/${path}`);
  }

  /** Auto-ID doc in `<branch>/<collection>`. */
  newDoc(collection: string): DocumentReference {
    return getFirestore().collection(`${this.branchPath}/${collection}`).doc();
  }

  set(ref: DocumentReference, data: Record<string, unknown>, options: SetOptions = {}): void {
    this.writes.push((transaction) => transaction.set(ref, data, options));
  }

  update(ref: DocumentReference, data: Record<string, unknown>): void {
    this.writes.push((transaction) => transaction.update(ref, data));
  }

  delete(ref: DocumentReference): void {
    this.writes.push((transaction) => transaction.delete(ref));
  }

  audit(entry: {
    action: string;
    documentPath: string;
    before?: unknown;
    after?: unknown;
    reason?: string;
  }): void {
    this.set(this.newDoc('auditLogs'), {
      actor: this.uid,
      action: entry.action,
      documentPath: entry.documentPath,
      before: entry.before ?? null,
      after: entry.after ?? null,
      reason: entry.reason ?? null,
      performedAt: serverTimestamp(),
    });
  }

  /** @internal */
  flush(): void {
    for (const transaction of this.writes) transaction(this.transaction);
  }
}

export interface CallableDef<S extends z.ZodType, R> {
  name: string;
  input: S;
  handler: (context: CallableContext, input: z.infer<S>) => Promise<R>;
}

export type Auth = { uid: string; token: TokenClaims } | undefined;

/** The signed-in, non-parent caller and the branch path their token was issued for; throws otherwise. */
export function signedInStaff(auth: Auth): { uid: string; branchPath: string; roleIds: number[] } {
  if (!auth) throw new HttpsError('unauthenticated', 'Please sign in to continue.');
  if (auth.token.personType === 'parent')
    throw new HttpsError(
      'permission-denied',
      'Your account can view information but cannot make changes.',
    );
  const roleIds = Array.isArray(auth.token.roleIds) ? auth.token.roleIds.map(Number) : [];
  return { uid: auth.uid, branchPath: branchPath(claimsBranch(auth.token)), roleIds };
}

/** Any callable definition, for lists of differently-typed callables. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any -- each entry keeps its own input type
export type AnyCallableDef = CallableDef<any, any>;

const REQUEST_TTL_MS = 7 * 24 * 60 * 60 * 1000;
const requestIdSchema = z.string().regex(/^[A-Za-z0-9_-]{8,64}$/);

/**
 * The shared callable pipeline (architecture §5): auth → access → validation →
 * idempotent replay → one transaction (state, audit, outbox, request record).
 */
export async function runCallable<S extends z.ZodType, R>(
  def: CallableDef<S, R>,
  auth: Auth,
  data: unknown,
): Promise<R> {
  return logged(def.name, { uid: auth?.uid }, () => runCallableUnlogged(def, auth, data));
}

async function runCallableUnlogged<S extends z.ZodType, R>(
  def: CallableDef<S, R>,
  auth: Auth,
  data: unknown,
): Promise<R> {
  const { uid, branchPath: branch, roleIds } = signedInStaff(auth);

  const raw = (data ?? {}) as Record<string, unknown>;
  const requestId = requestIdSchema.safeParse(raw.requestId);
  if (!requestId.success)
    throw new HttpsError(
      'invalid-argument',
      'This request could not be verified. Please refresh and try again.',
    );
  const parsed = def.input.safeParse(raw);
  if (!parsed.success) throw invalidInput(parsed.error);
  const input = parsed.data;

  const db = getFirestore();
  return db.runTransaction(async (transaction) => {
    const reqRef = db.doc(`${branch}/requests/${requestId.data}`);
    const accessRef = db.doc(`${branch}/userAccess/${uid}`);
    const [reqSnap, accessSnap] = await transaction.getAll(reqRef, accessRef);

    if (reqSnap.exists) {
      const previous = reqSnap.data()!;
      if (previous.uid !== uid || previous.fn !== def.name) {
        throw new HttpsError(
          'already-exists',
          'This request was already used. Please refresh and try again.',
        );
      }
      return previous.result as R;
    }
    if (!accessSnap.exists)
      throw new HttpsError(
        'failed-precondition',
        'Your session is still being set up. Please sign in again.',
      );
    const access = accessSnap.data() as UserAccess;

    const context = new CallableContext(transaction, branch, uid, access, roleIds);

    const result = await def.handler(context, input);
    context.set(reqRef, {
      uid,
      fn: def.name,
      result: result ?? null,
      performedAt: serverTimestamp(),
      expireAt: Timestamp.fromMillis(Date.now() + REQUEST_TTL_MS),
    });
    context.flush();
    return result;
  });
}

/** Exposes [def] as an `asia-south1` callable (region set globally in region.ts). */
export function callable<S extends z.ZodType, R>(def: CallableDef<S, R>) {
  return onCall((request) => runCallable(def, request.auth, request.data));
}

/**
 * Nests `a.b.c` names into `{ a: { b: { c: fn } } }`; grouped exports deploy as
 * `a-b-c` (callable names cannot contain dots), so a callable's name is its route.
 */
export function routes(functions: [string, unknown][]) {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any -- arbitrary nesting of deployable functions
  const tree: Record<string, any> = {};
  for (const [name, fn] of functions) {
    const path = name.split('.');
    let node = tree;
    for (const part of path.slice(0, -1)) node = node[part] ??= {};
    node[path.at(-1)!] = fn;
  }
  return tree;
}

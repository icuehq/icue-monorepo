import { type DocumentData, getFirestore, type Timestamp } from 'firebase-admin/firestore';
import type { Change } from '../shared/audit';
import { applyChange, mirrorWrites, prefixText, sameProjection } from '../shared/searchMirror';

/** Item search (architecture §10): a small projection is mirrored for web clients to query (`triggers.ts`). */
const FIELDS = [
  'name',
  'storeId',
  'categoryId',
  'status',
  'stockUnit',
  'tracking',
  'createdAt',
] as const;

/** The list-row fields mirrored into the search database, plus `prefixText` so a half-typed word matches (the text index covers name and prefixText). */
export const projectItem = (data: DocumentData) => ({
  ...Object.fromEntries(FIELDS.map((field) => [field, data[field] ?? null])),
  prefixText: prefixText(data.name ?? ''),
});

export const mirrorItem = mirrorWrites('inventoryItems', projectItem);

/**
 * Stock balance search: a balance holds only `itemId`, so the mirror adds the item's name (`itemName`, plus
 * `prefixText`) and keeps just the identity and filter fields; the client reads the quantities from `(default)`.
 * The text index covers itemName and prefixText (`firebase/scripts/create-search-index.sh`).
 */
const BALANCE_FIELDS = [
  'storeId',
  'itemId',
  'variantId',
  'batchNumber',
  'isBelowReorderLevel',
] as const;

export const projectBalance = (data: DocumentData, itemName: string) => ({
  ...Object.fromEntries(BALANCE_FIELDS.map((field) => [field, data[field] ?? null])),
  itemName,
  prefixText: prefixText(itemName),
});

const itemNameOf = async (branchPath: string, itemId: string) =>
  ((await getFirestore().doc(`${branchPath}/inventoryItems/${itemId}`).get()).data()?.name as
    string | undefined) ?? '';

const applyBalanceChange = async (
  branchPath: string,
  balanceId: string,
  after: DocumentData | undefined,
  changedAt?: Timestamp,
) => {
  const itemName = after ? await itemNameOf(branchPath, after.itemId) : '';
  return applyChange(
    'inventoryBalances',
    (data) => projectBalance(data, itemName),
    branchPath,
    balanceId,
    after,
    changedAt,
  );
};

/** Mirrors a balance write that changes its projection. */
export async function mirrorBalance({ branchPath, docId, before, after, changedAt }: Change) {
  if (!sameProjection((data) => projectBalance(data, ''), before, after))
    await applyBalanceChange(branchPath, docId, after, changedAt);
}

/** A renamed item renames its balances in the search mirror. */
export async function renameBalances({ branchPath, docId, before, after, changedAt }: Change) {
  if (!before || !after || before.name === after.name) return;
  const balances = await getFirestore()
    .collection(`${branchPath}/inventoryBalances`)
    .where('itemId', '==', docId)
    .get();
  await Promise.all(
    balances.docs.map((balance) =>
      applyBalanceChange(branchPath, balance.id, balance.data(), changedAt),
    ),
  );
}

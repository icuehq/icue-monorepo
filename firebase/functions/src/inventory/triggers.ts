import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import type { Change } from '../shared/audit';
import { BRANCH_TRIGGER, branchPathOf } from '../shared/branch';
import { mirrorBalance, mirrorItem, renameBalances } from './search';
import { recordStats } from './stats';

/**
 * The inventory collections without an audit log: one trigger per collection runs its search mirror and
 * Overview figures, so a write starts one function.
 */
const onWrite = (collection: string, ...extras: ((change: Change) => Promise<void>)[]) =>
  onDocumentWritten(`${BRANCH_TRIGGER}/${collection}/{docId}`, async (event) => {
    const change: Change = {
      branchPath: branchPathOf(event.params),
      docId: event.params.docId,
      before: event.data?.before.data(),
      after: event.data?.after.data(),
      changedAt: event.data?.after.updateTime,
    };
    await Promise.all([recordStats(collection, change), ...extras.map((extra) => extra(change))]);
  });

export const syncInventoryItems = onWrite('inventoryItems', mirrorItem, renameBalances);
export const syncInventoryBalances = onWrite('inventoryBalances', mirrorBalance);
export const syncInventoryAssets = onWrite('inventoryAssets');

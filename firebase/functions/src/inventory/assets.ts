import { type DocumentData, type DocumentReference, Timestamp } from 'firebase-admin/firestore';
import { z } from 'zod';
import type { CallableContext } from '../shared/callable';
import { openPurchaseRequestStatuses, PurchaseRequestStatus } from '../shared/contracts';
import { dayTimestamp, dayTimestampOrNull, isoDate, todayIST } from '../shared/dates';
import { serverTimestamp } from '../shared/firestore';
import { nextNumber } from '../shared/keys';
import {
  defineCallable,
  failed,
  id,
  missing,
  money,
  optionalText,
  text,
  usable,
} from '../shared/masters';
import {
  assertOwnStore,
  lineKey,
  positiveQuantity,
  roundQuantity,
  Stock,
  stockPerson,
} from './stock';

/** Individual assets: registration, custody, condition, retirement (FRS 10.19) and maintenance (FRS 10.20). */

/** Units registered by one call; each adds a few writes to the transaction. */
const MAX_BULK = 50;
const condition = z.enum(['new', 'good', 'fair', 'poor', 'damaged']);
// Maintenance status drives the asset status (architecture §6): `restoreTo` is what the asset was before.
/** Statuses an asset cannot leave through condition edits. */
const GONE = ['retired', 'disposed'];
/** Units received but not registered yet: only `register` may change them. */
function registered(asset: DocumentData) {
  if (asset.status === 'unregistered') throw failed('Register this asset first.');
}
/** A stored status as words: `under_maintenance` → `under maintenance`. */
const words = (status: string) => status.replaceAll('_', ' ');
const wrongStatus = (asset: DocumentData) =>
  failed(`This asset is ${words(asset.status)}, so this cannot be done.`);
const LIVE = ['open', 'assigned', 'in_progress', 'waiting_for_parts'];
const WORKING = {
  assigned: 'under_maintenance',
  waiting_for_parts: 'under_maintenance',
  in_progress: 'under_repair',
} as const;

async function loadAsset(context: CallableContext, assetId: string) {
  const ref = context.doc(`inventoryAssets/${assetId}`);
  const asset = (await context.transaction.get(ref)).data();
  if (!asset) throw missing('This asset');
  await assertOwnStore(context, asset.storeId);
  return { ref, asset };
}

/** Appends to the asset's history timeline (`inventoryAssets/{id}/history`). */
function hist(
  context: CallableContext,
  ref: DocumentReference,
  asset: DocumentData,
  type: string,
  detail: Record<string, unknown> = {},
) {
  context.set(ref.collection('history').doc(), {
    type,
    ...detail,
    performedBy: context.uid,
    performedAt: serverTimestamp(),
  });
}

const assignee = z.object({
  assignee: stockPerson,
  expectedReturn: isoDate.nullish(),
  remarks: optionalText,
});

/** Opens a custody record; the asset doc is updated by the caller. */
function openAssignment(
  context: CallableContext,
  asset: DocumentData,
  assetDocId: string,
  i: z.infer<typeof assignee>,
  condition: string,
  from?: string,
) {
  if (i.expectedReturn && i.expectedReturn < todayIST())
    throw failed('The return date has already passed. Choose today or a later date.');
  const ref = context.newDoc('inventoryAssetAssignments');
  context.set(ref, {
    assetId: assetDocId,
    assetName: asset.name,
    assignee: i.assignee,
    // A department ID is not a person's ERP ID, so it never matches a user's own-record rule.
    personErpId: i.assignee.type === 'department' ? null : i.assignee.personErpId,
    assignedDate: dayTimestamp(todayIST()),
    assignedAt: serverTimestamp(),
    assignedBy: context.uid,
    expectedReturn: dayTimestampOrNull(i.expectedReturn),
    conditionOut: condition,
    remarks: i.remarks ?? null,
    transferredFrom: from ?? null,
    returnedAt: null,
    returnedDate: null,
    conditionIn: null,
    closedAs: null,
  });
  return ref;
}

async function closeAssignment(
  context: CallableContext,
  asset: DocumentData,
  closedAs: 'returned' | 'transferred' | 'lost',
  condition: string | null,
) {
  const ref = context.doc(`inventoryAssetAssignments/${asset.activeAssignmentId}`);
  if (!(await context.transaction.get(ref)).exists) throw missing('This assignment');
  context.update(ref, {
    returnedAt: serverTimestamp(),
    returnedDate: dayTimestamp(todayIST()),
    returnedBy: context.uid,
    conditionIn: condition,
    closedAs,
  });
  return ref;
}

/** Status from what arrived (good + damaged) against each line. Mirrors `purchaseRequestStatus` in the inventory feature. */
export function purchaseRequestStatus(lines: DocumentData[]): PurchaseRequestStatus {
  const arrived = lines.map((line) => roundQuantity((line.received ?? 0) + (line.damaged ?? 0)));
  if (lines.every((line, index) => arrived[index] >= line.quantity))
    return PurchaseRequestStatus.received;
  return arrived.some((amount) => amount > 0)
    ? PurchaseRequestStatus.partiallyReceived
    : PurchaseRequestStatus.open;
}

/** Records an asset line's arrival on its purchase request, in the same transaction as the new assets. */
async function recordOnPurchaseRequest(
  context: CallableContext,
  requestId: string,
  i: { itemId: string; storeId: string; quantity: number; damaged: number },
  itemName: string,
) {
  const ref = context.doc(`inventoryPurchaseRequests/${requestId}`);
  const request = (await context.transaction.get(ref)).data();
  if (!request) throw missing('This purchase request');
  if (!(openPurchaseRequestStatuses as readonly string[]).includes(request.status))
    throw failed(`This purchase request is already ${words(request.status)}.`);
  if (request.storeId !== i.storeId)
    throw failed('This purchase request belongs to another store.');
  const lines = (request.lineItems as DocumentData[]).map((line) => ({ ...line }));
  const line = lines.find((candidate) => candidate.itemId === i.itemId);
  if (!line) throw failed(`${itemName} is not part of this purchase request.`);
  const pending = roundQuantity(line.quantity - (line.received ?? 0) - (line.damaged ?? 0));
  if (i.quantity + i.damaged > pending)
    throw failed(`Only ${pending} of ${itemName} are still to be received.`);
  line.received = (line.received ?? 0) + i.quantity;
  line.damaged = (line.damaged ?? 0) + i.damaged;
  const comment = `${itemName}: ${i.quantity} received${i.damaged ? `, ${i.damaged} damaged` : ''}`;
  context.update(ref, {
    lineItems: lines,
    status: purchaseRequestStatus(lines),
    history: [
      ...(request.history ?? []),
      { action: 'receive', comment, performedBy: context.uid, performedAt: Timestamp.now() },
    ],
    updatedAt: serverTimestamp(),
  });
  context.audit({
    action: 'inventoryPurchaseRequest.receive',
    documentPath: ref.path,
    after: { itemId: i.itemId, received: i.quantity, damaged: i.damaged },
  });
}

/** Counts one assigned unit as issued on the approved issue request it answers, in the same transaction. */
async function issueOnRequest(
  context: CallableContext,
  requestId: string,
  asset: DocumentData,
  assignee: { type: string; personErpId: number },
) {
  const ref = context.doc(`inventoryIssueRequests/${requestId}`);
  const request = (await context.transaction.get(ref)).data();
  if (!request) throw missing('This request');
  if (!['approved', 'partially_issued'].includes(request.status))
    throw failed(`This request is already ${words(request.status)}.`);
  if (request.storeId !== asset.storeId) throw failed('This asset is in another store.');
  if (assignee.type !== 'staff' || String(assignee.personErpId) !== request.createdBy)
    throw failed('Assign the asset to the person who made the request.');
  const lines = (request.lineItems as DocumentData[]).map((line) => ({ ...line }));
  const line = lines.find((candidate) => candidate.itemId === asset.itemId);
  if (!line) throw failed('This item is not part of the request.');
  if (line.quantityIssued + 1 > (line.quantityApproved ?? 0))
    throw failed('All approved units of this item are already issued.');
  line.quantityIssued += 1;
  const status = lines.every((row) => row.quantityIssued >= (row.quantityApproved ?? 0))
    ? 'issued'
    : 'partially_issued';
  context.update(ref, { lineItems: lines, status, updatedAt: serverTimestamp() });
  context.audit({
    action: 'inventoryIssueRequest.issue',
    documentPath: ref.path,
    before: { status: request.status },
    after: { status, itemId: asset.itemId },
  });
}

export const assets = {
  /**
   * Receive Stock for an asset-tracked item: `quantity` units enter the store as `unregistered` records (one per
   * physical unit; `code`, from the document ID, is the
   * asset ID people read and the barcode value). Their details are entered later by `register`.
   * With `purchaseRequestId` the arrival (and any `damaged` units, which create no asset) is recorded on that request.
   */
  receive: defineCallable({
    name: 'inventory.asset.receive',
    input: z
      .object({
        itemId: id,
        storeId: id,
        quantity: z.number().int().min(0).max(MAX_BULK),
        damaged: z.number().int().min(0).default(0),
        unitCost: money.nullish(),
        purchaseRequestId: id.nullish(),
      })
      .refine((i) => i.quantity > 0 || (i.purchaseRequestId && i.damaged > 0), {
        message: 'Enter the quantity you received.',
      })
      .refine((i) => i.damaged === 0 || i.purchaseRequestId, {
        message: 'Damaged items can only be recorded when receiving a purchase request.',
      }),
    handler: async (context, i) => {
      const item = usable(
        await context.transaction.get(context.doc(`inventoryItems/${i.itemId}`)),
        'This item',
        false,
      );
      await assertOwnStore(context, i.storeId);
      if (item.tracking !== 'asset') throw failed(`${item.name} is not set up as an asset.`);
      usable(
        await context.transaction.get(context.doc(`inventoryStores/${i.storeId}`)),
        'This store',
        false,
      );
      if (i.purchaseRequestId)
        await recordOnPurchaseRequest(context, i.purchaseRequestId, i, item.name);
      const ids: string[] = [];
      for (let unit = 0; unit < i.quantity; unit++) {
        const ref = context.newDoc('inventoryAssets');
        const asset = {
          // Keep in step with `InventoryAsset.code` (Dart), which shows it.
          code: `${ref.id.slice(0, 4)}-${ref.id.slice(4, 8)}`.toUpperCase(),
          itemId: i.itemId,
          name: item.name,
          categoryId: item.categoryId,
          storeId: i.storeId,
          status: 'unregistered',
          condition: 'new',
          price: i.unitCost ?? item.defaultPrice ?? null,
          receivedDate: dayTimestamp(todayIST()),
          serialNumber: null,
          make: null,
          model: null,
          purchaseDate: null,
          warranty: { start: null, end: null },
          activeAssignmentId: null,
          assignedTo: null,
          activeMaintenanceId: null,
          nextServiceDate: null,
          imagePath: null,
          createdAt: serverTimestamp(),
          createdBy: context.uid,
          updatedAt: serverTimestamp(),
        };
        context.set(ref, asset);
        hist(context, ref, asset, 'received');
        context.audit({
          action: 'inventoryAsset.receive',
          documentPath: ref.path,
          after: { itemId: i.itemId },
        });
        ids.push(ref.id);
      }
      return { id: ids[0] ?? i.purchaseRequestId, ids };
    },
  }),

  /** Registers one received (`unregistered`) unit: its details are entered and it becomes `available`. */
  register: defineCallable({
    name: 'inventory.asset.register',
    input: z.object({
      id,
      name: z.string().trim().min(1).max(120).optional(),
      serialNumber: text(120),
      make: text(120),
      model: text(120),
      purchaseDate: isoDate.nullish(),
      price: money.nullish(),
      warrantyStart: isoDate.nullish(),
      warrantyEnd: isoDate.nullish(),
      condition,
    }),
    handler: async (context, i) => {
      const { ref, asset } = await loadAsset(context, i.id);
      if (asset.status !== 'unregistered') throw failed('This asset is already registered.');
      if (i.warrantyStart && i.warrantyEnd && i.warrantyEnd < i.warrantyStart)
        throw failed('The warranty end date is before the start date.');
      context.update(ref, {
        name: i.name ?? asset.name,
        serialNumber: i.serialNumber ?? null,
        make: i.make ?? null,
        model: i.model ?? null,
        purchaseDate: dayTimestampOrNull(i.purchaseDate),
        price: i.price ?? asset.price ?? null,
        warranty: {
          start: dayTimestampOrNull(i.warrantyStart),
          end: dayTimestampOrNull(i.warrantyEnd),
        },
        condition: i.condition,
        status: 'available',
        registeredBy: context.uid,
        registeredAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      hist(context, ref, asset, 'registered', { condition: i.condition });
      context.audit({
        action: 'inventoryAsset.register',
        documentPath: ref.path,
        before: { status: asset.status },
        after: { status: 'available' },
      });
      return { id: ref.id };
    },
  }),

  /** Hands an available asset to a person or department; `issueRequestId` counts it as issued on that request. */
  assign: defineCallable({
    name: 'inventory.asset.assign',
    input: assignee.extend({
      id,
      condition: condition.optional(),
      issueRequestId: id.nullish(),
    }),
    handler: async (context, i) => {
      const { ref, asset } = await loadAsset(context, i.id);
      if (asset.status !== 'available' || asset.activeAssignmentId) throw wrongStatus(asset);
      if (i.issueRequestId) await issueOnRequest(context, i.issueRequestId, asset, i.assignee);
      const condition = i.condition ?? asset.condition;
      const aRef = openAssignment(context, asset, ref.id, i, condition);
      context.update(ref, {
        status: 'assigned',
        activeAssignmentId: aRef.id,
        assignedTo: i.assignee,
        condition,
        updatedAt: serverTimestamp(),
      });
      hist(context, ref, asset, 'assigned', { assignee: i.assignee, assignmentId: aRef.id });
      context.audit({
        action: 'inventoryAsset.assign',
        documentPath: ref.path,
        before: { status: asset.status },
        after: { assignee: i.assignee },
      });
      return { id: ref.id, assignmentId: aRef.id };
    },
  }),

  /** Custody moves to another person or department; the previous assignment is closed and kept. */
  transfer: defineCallable({
    name: 'inventory.asset.transfer',
    input: assignee.extend({ id, condition: condition.optional() }),
    handler: async (context, i) => {
      const { ref, asset } = await loadAsset(context, i.id);
      if (asset.status !== 'assigned') throw wrongStatus(asset);
      const from = asset.assignedTo as { type: string; personErpId: number };
      if (from.type === i.assignee.type && from.personErpId === i.assignee.personErpId)
        throw failed('This asset is already with this person or department.');
      const condition = i.condition ?? asset.condition;
      const oldRef = await closeAssignment(context, asset, 'transferred', condition);
      const aRef = openAssignment(context, asset, ref.id, i, condition, oldRef.id);
      context.update(ref, {
        activeAssignmentId: aRef.id,
        assignedTo: i.assignee,
        condition,
        updatedAt: serverTimestamp(),
      });
      hist(context, ref, asset, 'transferred', { from, to: i.assignee, assignmentId: aRef.id });
      context.audit({
        action: 'inventoryAsset.transfer',
        documentPath: ref.path,
        before: { assignedTo: from },
        after: { assignedTo: i.assignee },
      });
      return { id: ref.id, assignmentId: aRef.id };
    },
  }),

  /** Back to the store; a damaged return makes the asset `damaged` until its condition is reviewed. */
  return: defineCallable({
    name: 'inventory.asset.return',
    input: z.object({ id, condition, remarks: optionalText }),
    handler: async (context, i) => {
      const { ref, asset } = await loadAsset(context, i.id);
      if (asset.status !== 'assigned') throw wrongStatus(asset);
      await closeAssignment(context, asset, 'returned', i.condition);
      const status = i.condition === 'damaged' ? 'damaged' : 'available';
      context.update(ref, {
        status,
        activeAssignmentId: null,
        assignedTo: null,
        condition: i.condition,
        updatedAt: serverTimestamp(),
      });
      hist(context, ref, asset, 'returned', { condition: i.condition, remarks: i.remarks ?? null });
      context.audit({
        action: 'inventoryAsset.return',
        documentPath: ref.path,
        before: { status: asset.status },
        after: { status, condition: i.condition },
      });
      return { id: ref.id, status };
    },
  }),

  /**
   * Updates the condition, and optionally moves the asset between `available`, `damaged` and `lost`.
   * Maintenance owns the status while a job is live; an assigned asset can only be written off as lost.
   */
  setCondition: defineCallable({
    name: 'inventory.asset.setCondition',
    input: z.object({
      id,
      condition,
      status: z.enum(['available', 'damaged', 'lost']).optional(),
      remarks: optionalText,
    }),
    handler: async (context, i) => {
      const { ref, asset } = await loadAsset(context, i.id);
      registered(asset);
      if (GONE.includes(asset.status)) throw wrongStatus(asset);
      const patch: Record<string, unknown> = {
        condition: i.condition,
        updatedAt: serverTimestamp(),
      };
      if (i.status && i.status !== asset.status) {
        if (asset.activeMaintenanceId)
          throw failed('This asset is under maintenance. Finish the maintenance request first.');
        if (asset.status === 'assigned') {
          if (i.status !== 'lost') throw failed('Return the asset first.');
          await closeAssignment(context, asset, 'lost', null);
          Object.assign(patch, { activeAssignmentId: null, assignedTo: null });
        }
        patch.status = i.status;
      }
      context.update(ref, patch);
      hist(context, ref, asset, 'condition', {
        condition: i.condition,
        status: i.status ?? asset.status,
        remarks: i.remarks ?? null,
      });
      context.audit({
        action: 'inventoryAsset.setCondition',
        documentPath: ref.path,
        before: { status: asset.status, condition: asset.condition },
        after: { status: patch.status ?? asset.status, condition: i.condition },
      });
      return { id: ref.id };
    },
  }),

  /** Retire an unused asset, then optionally mark it disposed. Neither can be assigned again. */
  retire: defineCallable({
    name: 'inventory.asset.retire',
    input: z.object({
      id,
      status: z.enum(['retired', 'disposed']),
      reason: z.string().trim().min(1).max(500),
    }),
    handler: async (context, i) => {
      const { ref, asset } = await loadAsset(context, i.id);
      const from =
        i.status === 'disposed'
          ? ['available', 'damaged', 'lost', 'retired']
          : ['available', 'damaged', 'lost'];
      if (!from.includes(asset.status))
        throw asset.status === 'assigned' ? failed('Return the asset first.') : wrongStatus(asset);
      context.update(ref, {
        status: i.status,
        retireReason: i.reason,
        retiredAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      hist(context, ref, asset, i.status, { reason: i.reason });
      context.audit({
        action: `inventoryAsset.${i.status}`,
        documentPath: ref.path,
        before: { status: asset.status },
        after: { status: i.status },
        reason: i.reason,
      });
      return { id: ref.id };
    },
  }),
};

export const maintenance = {
  /** Reports a fault (no `id`) or edits a live job. Raising one puts the asset `under_maintenance`. */
  save: defineCallable({
    name: 'inventory.maintenance.save',
    input: z.object({
      id: id.optional(),
      assetId: id,
      issue: z.string().trim().min(1).max(1000),
      priority: z.enum(['low', 'medium', 'high', 'urgent']),
      technician: text(120),
      reportedDate: isoDate.optional(),
      nextServiceDate: isoDate.nullish(),
    }),
    handler: async (context, i) => {
      const fields = {
        issue: i.issue,
        priority: i.priority,
        technician: i.technician ?? null,
        nextServiceDate: dayTimestampOrNull(i.nextServiceDate),
        updatedAt: serverTimestamp(),
      };
      if (i.id) {
        const ref = context.doc(`inventoryMaintenanceJobs/${i.id}`);
        const maintenanceJob = (await context.transaction.get(ref)).data();
        if (!maintenanceJob) throw missing('This maintenance request');
        if (maintenanceJob.assetId !== i.assetId)
          throw failed('The asset on a maintenance request cannot be changed.');
        await loadAsset(context, i.assetId);
        if (!LIVE.includes(maintenanceJob.status))
          throw failed(`This request is already ${words(maintenanceJob.status)}.`);
        context.update(ref, {
          ...fields,
          ...(i.reportedDate ? { reportedDate: dayTimestamp(i.reportedDate) } : {}),
        });
        context.audit({
          action: 'inventoryMaintenanceJobs.update',
          documentPath: ref.path,
          before: { priority: maintenanceJob.priority },
          after: { priority: i.priority },
        });
        return { id: ref.id, number: maintenanceJob.number };
      }
      const { ref: aRef, asset } = await loadAsset(context, i.assetId);
      registered(asset);
      if (asset.status === 'lost' || GONE.includes(asset.status)) throw wrongStatus(asset);
      if (asset.activeMaintenanceId)
        throw failed('This asset already has an open maintenance request.');
      const reported = i.reportedDate ?? todayIST();
      if (reported > todayIST()) throw failed('The reported date cannot be in the future.');
      const number = await nextNumber(context, 'MNT');
      const ref = context.newDoc('inventoryMaintenanceJobs');
      context.set(ref, {
        ...fields,
        number,
        assetId: aRef.id,
        assetName: asset.name,
        reportedDate: dayTimestamp(reported),
        reportedBy: context.uid,
        reportedByErpId: context.access.personErpId ?? null,
        repairDetails: null,
        cost: null,
        partsUsed: [],
        attachments: [],
        status: 'open',
        restoreTo: asset.status,
        completedDate: null,
        createdAt: serverTimestamp(),
        createdBy: context.uid,
      });
      context.update(aRef, {
        status: 'under_maintenance',
        activeMaintenanceId: ref.id,
        updatedAt: serverTimestamp(),
      });
      hist(context, aRef, asset, 'maintenance.open', { number, issue: i.issue });
      context.audit({
        action: 'inventoryMaintenanceJobs.create',
        documentPath: ref.path,
        after: { number, assetId: i.assetId },
      });
      return { id: ref.id, number };
    },
  }),

  /**
   * Moves a live job on. Completing needs the repair cost (0 is fine) and frees the asset; cancelling puts the
   * asset back as it was. Parts are drawn from store stock as `issue` movements, once per call (never reversed).
   */
  setStatus: defineCallable({
    name: 'inventory.maintenance.setStatus',
    input: z.object({
      id,
      status: z.enum(['assigned', 'in_progress', 'waiting_for_parts', 'completed', 'cancelled']),
      technician: text(120),
      repairDetails: z.string().trim().max(1000).nullish(),
      cost: money.nullish(),
      nextServiceDate: isoDate.nullish(),
      condition: condition.optional(),
      parts: z
        .array(z.object({ ...lineKey, storeId: id, quantity: positiveQuantity }))
        .max(20)
        .default([]),
    }),
    handler: async (context, i) => {
      const ref = context.doc(`inventoryMaintenanceJobs/${i.id}`);
      const maintenanceJob = (await context.transaction.get(ref)).data();
      if (!maintenanceJob) throw missing('This maintenance request');
      if (!LIVE.includes(maintenanceJob.status))
        throw failed(`This request is already ${words(maintenanceJob.status)}.`);
      const technician = i.technician ?? maintenanceJob.technician;
      const cost = i.cost ?? maintenanceJob.cost;
      if (i.status === 'assigned' && !technician) throw failed('Enter the technician’s name.');
      if (i.status === 'completed' && cost == null)
        throw failed('Enter the repair cost. Enter 0 if it was free.');
      const { ref: aRef, asset } = await loadAsset(context, maintenanceJob.assetId);

      const used = [];
      if (i.parts.length) {
        const stock = new Stock(context);
        for (const part of i.parts) {
          await stock.store(part.storeId);
          const item = await stock.item(part.itemId, part.variantId);
          for (const balance of await stock.allocate(
            part.storeId,
            item,
            part.variantId,
            part.quantity,
          )) {
            stock.move(balance.bal, 'available', -balance.quantity, {
              type: 'issue',
              referenceType: 'maintenance',
              referenceId: ref.id,
            });
            used.push({
              itemId: part.itemId,
              variantId: part.variantId ?? null,
              storeId: part.storeId,
              balanceId: balance.bal.id,
              quantity: balance.quantity,
              unitCost: balance.bal.data.unitCost,
            });
          }
        }
        await stock.finish();
      }

      const done = i.status === 'completed' || i.status === 'cancelled';
      const nextServiceDate = i.nextServiceDate
        ? dayTimestamp(i.nextServiceDate)
        : maintenanceJob.nextServiceDate;
      context.update(ref, {
        status: i.status,
        technician: technician ?? null,
        cost: cost ?? null,
        repairDetails: i.repairDetails ?? maintenanceJob.repairDetails,
        nextServiceDate,
        partsUsed: [...maintenanceJob.partsUsed, ...used],
        completedDate: done ? dayTimestamp(todayIST()) : null,
        updatedAt: serverTimestamp(),
      });
      const patch: Record<string, unknown> = { updatedAt: serverTimestamp() };
      if (done) {
        // A repaired `damaged` asset is usable again; cancelling leaves it as it was.
        Object.assign(patch, {
          status:
            i.status === 'completed' && maintenanceJob.restoreTo === 'damaged'
              ? 'available'
              : maintenanceJob.restoreTo,
          activeMaintenanceId: null,
          ...(i.status === 'completed' && {
            nextServiceDate,
            ...(i.condition && { condition: i.condition }),
          }),
        });
      } else {
        patch.status = WORKING[i.status as keyof typeof WORKING];
      }
      context.update(aRef, patch);
      hist(context, aRef, asset, `maintenance.${i.status}`, {
        number: maintenanceJob.number,
        cost: cost ?? null,
      });
      context.audit({
        action: 'inventoryMaintenanceJobs.setStatus',
        documentPath: ref.path,
        before: { status: maintenanceJob.status },
        after: { status: i.status, cost: cost ?? null },
      });
      return { id: ref.id, status: i.status };
    },
  }),
};

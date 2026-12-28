import { getFirestore } from 'firebase-admin/firestore';
import type { Change } from '../shared/audit';
import { chunks, IN_LIMIT, post } from '../shared/outbox';

const CATEGORY = 'inventory.issueRequest';

/**
 * Who may decide a request (`categoryApprover` in `firestore.rules`), never the requester: the category's
 * picked people and approving roles, or with no approvers everyone holding the Inventory tile. Store
 * managers of other stores cannot decide it, so their role alone does not get them the notice.
 */
async function approverUids(branchPath: string, request: FirebaseFirestore.DocumentData) {
  const db = getFirestore();
  const category = (
    await db.doc(`${branchPath}/inventoryCategories/${request.categoryId}`).get()
  ).data();
  const access = db.collection(`${branchPath}/userAccess`);
  const anyStaff = !category?.approvers?.length;
  const snapshots = anyStaff
    ? [await access.where('inventoryAccess', '==', true).get()]
    : await Promise.all(
        chunks<number>(category.approverRoleIds ?? [], IN_LIMIT).map((roleIds) =>
          access.where('roleIds', 'array-contains-any', roleIds).get(),
        ),
      );
  const store = (await db.doc(`${branchPath}/inventoryStores/${request.storeId}`).get()).data();
  const uids = new Set<string>(anyStaff ? [] : category.approverIds);
  for (const holder of snapshots.flatMap((snapshot) => snapshot.docs)) {
    const roleIds: number[] = holder.get('roleIds') ?? [];
    const otherStore =
      roleIds.includes(44) && !roleIds.includes(4) && store?.managerId !== holder.id;
    if (!otherStore) uids.add(holder.id);
  }
  uids.delete(request.createdBy);
  return [...uids];
}

/**
 * Notices for issue requests, which the client writes directly: approvers hear of a new one, the
 * requester of the decision. Runs inside the collection's audit trigger; the fixed outbox keys keep a
 * redelivered trigger from sending twice.
 */
export async function noticeIssueRequest({
  branchPath,
  docId,
  before,
  after: request,
}: Change): Promise<void> {
  if (!request) return;
  const data = { issueRequestId: docId };
  if (!before && request.status === 'pending') {
    const uids = await approverUids(branchPath, request);
    if (!uids.length) return;
    await post(getFirestore(), branchPath, `inventory-request__${docId}`, {
      to: { uids },
      category: CATEGORY,
      title: 'Item request to approve',
      body: `${request.requesterName ?? 'A staff member'} raised ${request.number}: ${request.purpose}`,
      data,
    });
  } else if (
    before?.status === 'pending' &&
    (request.status === 'approved' || request.status === 'rejected')
  ) {
    const comment = request.approval?.comment;
    await post(getFirestore(), branchPath, `inventory-decision__${docId}`, {
      to: { uids: [request.createdBy] },
      category: CATEGORY,
      title: request.status === 'approved' ? 'Item request approved' : 'Item request rejected',
      body: `${request.number} was ${request.status}${comment ? `: ${comment}` : '.'}`,
      data,
    });
  }
}

import { beforeEach, describe, expect, it } from 'vitest';
import { noticeIssueRequest } from '../src/inventory/notices';
import { clearFirestore, db } from './setup';

const BRANCH = 'orgs/8/zones/147/branches/427';
const request = {
  categoryId: 'c',
  storeId: 's',
  createdBy: 'req',
  number: 'IR/1',
  purpose: 'Lab',
  status: 'pending',
};
const notice = async (key: string) => (await db().doc(`${BRANCH}/outbox/${key}`).get()).data();
const seed = (path: string, data: object) => db().doc(`${BRANCH}/${path}`).set(data);
const run = (before: object | undefined, after: object) =>
  noticeIssueRequest({ branchPath: BRANCH, docId: 'r', before, after });

describe('issue request notices', () => {
  beforeEach(async () => {
    await clearFirestore();
    await seed('inventoryStores/s', { managerId: 'manager' });
    await seed('userAccess/req', { roleIds: [7], inventoryAccess: true });
    await seed('userAccess/head', { roleIds: [7] });
    await seed('userAccess/manager', { roleIds: [44], inventoryAccess: true });
    await seed('userAccess/elsewhere', { roleIds: [44, 7], inventoryAccess: true });
  });

  it('tells the approving roles and picked people, not the requester', async () => {
    await seed('inventoryCategories/c', {
      approvers: [{ roleId: 7 }],
      approverRoleIds: [7],
      approverIds: ['picked'],
    });
    await run(undefined, request);
    expect((await notice('inventory-request__r'))?.to.uids.sort()).toEqual(['head', 'picked']);
  });

  it('with no approvers tells the Inventory users who may decide', async () => {
    await seed('inventoryCategories/c', {});
    await run(undefined, request);
    expect((await notice('inventory-request__r'))?.to.uids).toEqual(['manager']);
  });

  it('tells the requester the decision, and nothing on a cancellation', async () => {
    await run(request, { ...request, status: 'cancelled' });
    expect(await notice('inventory-decision__r')).toBeUndefined();
    await run(request, { ...request, status: 'rejected', approval: { comment: 'No stock' } });
    expect(await notice('inventory-decision__r')).toMatchObject({
      to: { uids: ['req'] },
      body: 'IR/1 was rejected: No stock',
    });
  });
});

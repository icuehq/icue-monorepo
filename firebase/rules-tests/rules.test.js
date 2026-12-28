import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { addDoc, collection, getAggregateFromServer, sum, deleteDoc, deleteField, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where, writeBatch } from 'firebase/firestore';
import { getBytes, ref, uploadString } from 'firebase/storage';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';

let env;
const staff = { orgId: 8, zoneId: 147, branchId: 427, personType: 'staff', personErpId: 884 };
const parent = { orgId: 8, zoneId: 147, branchId: 427, personType: 'parent', wardStudentIds: [501] };
const db = (uid, claims = uid.startsWith('nostaff') ? parent : staff) => env.authenticatedContext(uid, claims).firestore();
const anon = () => env.unauthenticatedContext().firestore();

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-icue',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
    storage: { rules: readFileSync('../storage.rules', 'utf8') },
 });
});
afterAll(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (context) => {
    const firestore = context.firestore();
    await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/1'), { permissions: ['inventory.items.view'] });
    await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/2'), { permissions: [] });
    await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/config/rolePermissions'), { roles: {} });
    await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/notifications/e__1'), { uid: '1', title: 't' });
    await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/notifications/e__2'), { uid: '2', title: 't' });
    for (const collectionName of ['auditLogs', 'requests', 'uniqueKeys', 'outbox', 'counters']) {
      await setDoc(doc(firestore, `orgs/8/zones/147/branches/427/${collectionName}/x`), { a: 1 });
   }
    await setDoc(doc(firestore, 'devices/2/tokens/t'), { token: 't' });
    await uploadString(ref(context.storage(), 'orgs/8/zones/147/branches/427/inv/inventoryItems/i1/a.png'), 'x');
 });
});

describe('school data', () => {
  it('userAccess: own only, same school only, never writable', async () => {
    await assertSucceeds(getDoc(doc(db('1'), 'orgs/8/zones/147/branches/427/userAccess/1')));
    await assertFails(getDoc(doc(db('1'), 'orgs/8/zones/147/branches/427/userAccess/2')));
    await assertFails(getDoc(doc(db('1', { ...staff, branchId: 428 }), 'orgs/8/zones/147/branches/427/userAccess/1')));
    await assertFails(getDoc(doc(anon(), 'orgs/8/zones/147/branches/427/userAccess/1')));
    await assertFails(setDoc(doc(db('1'), 'orgs/8/zones/147/branches/427/userAccess/1'), { permissions: ['inventory.settings'] }));
 });

  it('config: readable in own school only', async () => {
    await assertSucceeds(getDoc(doc(db('2'), 'orgs/8/zones/147/branches/427/config/rolePermissions')));
    await assertFails(getDoc(doc(db('2', { ...staff, branchId: 428 }), 'orgs/8/zones/147/branches/427/config/rolePermissions')));
    await assertFails(setDoc(doc(db('1'), 'orgs/8/zones/147/branches/427/config/rolePermissions'), { roles: {} }));
 });

  it('notifications: own only, list must filter by uid', async () => {
    const firestore = db('1');
    await assertSucceeds(getDoc(doc(firestore, 'orgs/8/zones/147/branches/427/notifications/e__1')));
    await assertFails(getDoc(doc(firestore, 'orgs/8/zones/147/branches/427/notifications/e__2')));
    await assertSucceeds(getDocs(query(collection(firestore, 'orgs/8/zones/147/branches/427/notifications'), where('uid', '==', '1'))));
    await assertFails(getDocs(collection(firestore, 'orgs/8/zones/147/branches/427/notifications')));
 });

  it('internal collections: no client read or write', async () => {
    for (const collectionName of ['auditLogs', 'requests', 'uniqueKeys', 'outbox']) {
      await assertFails(getDoc(doc(db('1'), `orgs/8/zones/147/branches/427/${collectionName}/x`)));
      await assertFails(setDoc(doc(db('1'), `orgs/8/zones/147/branches/427/${collectionName}/y`), { a: 1 }));
   }
 });

  it('counters: any user holding a permission may bump them, nobody else', async () => {
    await assertSucceeds(setDoc(doc(db('1'), 'orgs/8/zones/147/branches/427/counters/PR_2026-27'), { next: 1 }));
    await assertSucceeds(getDoc(doc(db('1'), 'orgs/8/zones/147/branches/427/counters/PR_2026-27')));
    await assertFails(setDoc(doc(db('2', parent), 'orgs/8/zones/147/branches/427/counters/PR_2026-27'), { next: 9 }));
    await assertFails(setDoc(doc(db('1', { ...staff, branchId: 428 }), 'orgs/8/zones/147/branches/427/counters/PR_2026-27'), { next: 9 }));
 });

  it('module collections: no client writes, no reads without a rule', async () => {
    await assertFails(setDoc(doc(db('1', parent), 'orgs/8/zones/147/branches/427/inventoryBalances/b1'), {}));
    await assertFails(getDoc(doc(db('1', parent), 'orgs/8/zones/147/branches/427/inventoryBalances/b1')));
 });
});

describe('inventory masters', () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/3'), { permissions: ['inventory.settings'] });
      for (const collectionName of ['inventoryCategories', 'inventoryUnits', 'inventoryItems']) await setDoc(doc(firestore, `orgs/8/zones/147/branches/427/${collectionName}/a`), { name: 'a' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryItems/a/variants/v'), { sku: 'v' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryStores/s31'), {});
   }),
  );

  it('categories, units, items, variants: readable with inv.items.view, never writable', async () => {
    for (const documentPath of ['inventoryCategories/a', 'inventoryUnits/a', 'inventoryItems/a', 'inventoryItems/a/variants/v']) {
      await assertSucceeds(getDoc(doc(db('1'), `orgs/8/zones/147/branches/427/${documentPath}`)));
      await assertFails(getDoc(doc(db('2', parent), `orgs/8/zones/147/branches/427/${documentPath}`)));
      await assertFails(getDoc(doc(db('1', { ...staff, branchId: 428 }), `orgs/8/zones/147/branches/427/${documentPath}`)));
      await assertFails(setDoc(doc(db('1', parent), `orgs/8/zones/147/branches/427/${documentPath}`), { name: 'x' }));
   }
 });

  it('masters: plain client CRUD for the managing permission only, in own school', async () => {
    await env.withSecurityRulesDisabled((context) =>
      Promise.all([
        setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/userAccess/m1'), { permissions: ['inventory.items.manage'] }),
        setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/userAccess/m2'), { permissions: [] }),
        setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/userAccess/m3'), { permissions: [] }),
      ]),
    );
    const cases = [
      ['3', 'inventoryCategories/tools'],
      ['3', 'inventoryUnits/box'],
      ['3', 'inventoryStores/main'],
      ['m1', 'inventoryItems/pen'],
      ['m1', 'inventoryItems/pen/variants/pen-red'],
      ['m2', 'libraries/main'],
      ['m3', 'libraryCategories/fiction'],
    ];
    for (const [uid, documentPath] of cases) {
      const path = `orgs/8/zones/147/branches/427/${documentPath}`;
      await assertSucceeds(setDoc(doc(db(uid), path), { code: 'x', name: 'x' }));
      // Units are never edited.
      const update = documentPath.startsWith('inventoryUnits/') ? assertFails : assertSucceeds;
      await update(updateDoc(doc(db(uid), path), { status: 'inactive' }));
      // Inventory masters need the permission; Library ones need any non-parent staff.
      const outsider = db('nostaff-p');
      await assertFails(updateDoc(doc(outsider, path), { name: 'y' }));
      await assertFails(setDoc(doc(db(uid, { ...staff, branchId: 428 }), path), { name: 'z' }));
      await assertSucceeds(deleteDoc(doc(db(uid), path)));
   }
 });

  it('library categories: only two levels', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/userAccess/m3'), { permissions: [] }),
    );
    await assertSucceeds(setDoc(doc(db('m3'), 'orgs/8/zones/147/branches/427/libraryCategories/top'), { name: 'Science', parentId: null }));
    await assertSucceeds(setDoc(doc(db('m3'), 'orgs/8/zones/147/branches/427/libraryCategories/sub'), { name: 'Physics', parentId: 'top' }));
    await assertFails(setDoc(doc(db('m3'), 'orgs/8/zones/147/branches/427/libraryCategories/deep'), { name: 'Optics', parentId: 'sub' }));
 });

  it('stores: school-wide reads for stock viewers and settings users', async () => {
    await assertSucceeds(getDoc(doc(db('3'), 'orgs/8/zones/147/branches/427/inventoryStores/s31')));
    await assertFails(getDoc(doc(db('1', parent), 'orgs/8/zones/147/branches/427/inventoryStores/s31')));
    await assertFails(getDoc(doc(db('3', { ...staff, branchId: 428 }), 'orgs/8/zones/147/branches/427/inventoryStores/s31')));
    await assertSucceeds(getDocs(collection(db('3'), 'orgs/8/zones/147/branches/427/inventoryStores')));
    await assertFails(setDoc(doc(db('1', parent), 'orgs/8/zones/147/branches/427/inventoryStores/s31'), {}));
 });
});

// The `lastWrite` stamp inventory documents carry (written by [user]).
const stamp = (action, uid = '4') => {
  const result = { by: uid, action };
  result['at'] = serverTimestamp();
  return result;
};
const mark = (user, action = 'inventory.test') => ({ lastWrite: stamp(action, user) });

describe('inventory stock', () => {
  const STOCK = ['inventoryBalances', 'inventoryMovements', 'inventoryIssues', 'inventoryReturns', 'inventoryAdjustments', 'inventoryUnavailableStock'];
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      const access = (permissions) => ({ permissions });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/view'), access(['inventory.stock.view']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/op'), access(['inventory.stock.operate']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/req'), access(['inventory.issue.request']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/apr'), access(['inventory.issue.approve']));
      for (const collectionName of STOCK) {
        await setDoc(doc(firestore, `orgs/8/zones/147/branches/427/${collectionName}/a31`), {});
     }
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryIssues/a31'), { acknowledgement: null });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1'), { createdBy: 'req', status: 'pending', categoryId: 'open' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryCategories/open'), { name: 'Open' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryCategories/gated'), {
        name: 'Gated', requesterRoleIds: [5], approvers: [{ roleId: 7, userIds: [] }, { roleId: 8, userIds: ['picked'] }],
        approverRoleIds: [7], approverIds: ['picked'],
      });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryIssueRequests/g1'), { createdBy: 'req', status: 'pending', categoryId: 'gated' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryItems/i'), { name: 'i' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryStores/s31'), {});
   }),
  );

  it('balances, ledger and documents: stock viewers only, never writable', async () => {
    for (const collectionName of STOCK) {
      await assertSucceeds(getDoc(doc(db('view'), `orgs/8/zones/147/branches/427/${collectionName}/a31`)));
      await assertFails(getDoc(doc(db('req', parent), `orgs/8/zones/147/branches/427/${collectionName}/a31`)));
      await assertFails(getDoc(doc(db('view', { ...staff, branchId: 428 }), `orgs/8/zones/147/branches/427/${collectionName}/a31`)));
      await assertFails(setDoc(doc(db('view', parent), `orgs/8/zones/147/branches/427/${collectionName}/a31`), {}));
   }
    await assertSucceeds(getDocs(collection(db('view'), 'orgs/8/zones/147/branches/427/inventoryBalances')));
 });

  it('receive stock: operators write ledger rows, adjustments and balances in the branch', async () => {
    const write = (user, path, data) => setDoc(doc(db(user), `orgs/8/zones/147/branches/427/${path}`), { ...mark(user), ...data });
    for (const collectionName of ['inventoryAdjustments', 'inventoryMovements']) {
      await assertSucceeds(write('op', `${collectionName}/n1`, { createdBy: 'op' }));
      await assertFails(write('op', `${collectionName}/n3`, { createdBy: 'someone' }));
      await assertFails(write('nostaff-view', `${collectionName}/n4`, { createdBy: 'nostaff-view' }));
      await assertFails(write('op', `${collectionName}/a31`, { createdBy: 'op' }));
   }
    await assertFails(setDoc(doc(db('op'), 'orgs/8/zones/147/branches/427/inventoryAdjustments/n5'), { createdBy: 'op' })); // unstamped
    await assertSucceeds(write('op', 'inventoryBalances/a31', {}));
    await assertFails(write('nostaff-view', 'inventoryBalances/a31', {}));
    await assertSucceeds(write('op', 'inventoryIssues/n1', { createdBy: 'op' }));
    await assertFails(write('nostaff-view', 'inventoryIssues/n3', { createdBy: 'nostaff-view' }));
 });

  it('acknowledge issue: operators fill the empty acknowledgement once', async () => {
    const acknowledge = (user, data, path = 'inventoryIssues/a31') => updateDoc(doc(db(user), `orgs/8/zones/147/branches/427/${path}`), { ...mark(user), ...data });
    const receipt = { acknowledgement: { performedBy: 'op' }, updatedAt: 1 };
    await assertFails(acknowledge('view', receipt));
    await assertFails(acknowledge('op', { ...receipt, acknowledgement: { performedBy: 'someone' } }));
    await assertSucceeds(acknowledge('op', receipt));
    // Once filled, the acknowledgement cannot be replaced.
    await assertFails(acknowledge('op', { acknowledgement: { performedBy: 'op', note: 'again' }, updatedAt: 2 }));
 });

  it('returns: operators write returns and register entries, and only move the issue\'s returned quantities', async () => {
    const write = (user, path, data) => setDoc(doc(db(user), `orgs/8/zones/147/branches/427/${path}`), { ...mark(user), ...data });
    for (const collectionName of ['inventoryReturns', 'inventoryAdjustments', 'inventoryUnavailableStock']) {
      await assertSucceeds(write('op', `${collectionName}/n1`, { createdBy: 'op' }));
      await assertFails(write('nostaff-view', `${collectionName}/n3`, { createdBy: 'nostaff-view' }));
   }
    const update = (user, data) => updateDoc(doc(db(user), 'orgs/8/zones/147/branches/427/inventoryIssues/a31'), { ...mark(user), ...data });
    await assertFails(update('nostaff-view', { lineItems: [], updatedAt: 1 }));
    await assertSucceeds(update('op', { lineItems: [], updatedAt: 1 }));
 });

  it('resolve unavailable stock: operators close open entries, resolution fields only', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/inventoryUnavailableStock/u1'), { status: 'open' }),
    );
    const resolve = (user, data, path = 'inventoryUnavailableStock/u1') => updateDoc(doc(db(user), `orgs/8/zones/147/branches/427/${path}`), { ...mark(user), ...data });
    const resolution = { status: 'resolved', resolution: 'dispose', resolutionNote: null, resolvedAt: 1, resolvedBy: 'op', updatedAt: 1 };
    await assertFails(resolve('nostaff-view', resolution));
    await assertFails(resolve('op', { ...resolution, quantity: 0 }));
    await assertSucceeds(resolve('op', resolution));
    await assertFails(resolve('op', resolution));
 });

  it('issue stock: operators move an approved request to issued, nothing else', async () => {
    const issue = (user, data) => updateDoc(doc(db(user), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1'), { ...mark(user), ...data });
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1'), { status: 'approved' }),
    );
    const issued = { status: 'issued', lineItems: [], updatedAt: 1 };
    await assertFails(issue('nostaff-view', issued));
    await assertFails(issue('op', { ...issued, createdBy: 'op' }));
    await assertFails(issue('op', { ...issued, status: 'approved' }));
    await assertSucceeds(issue('op', issued));
    await assertFails(issue('op', { ...issued, status: 'partially_issued' }));
 });

  it('issue request submit: requesters create pending requests in the branch, as themselves', async () => {
    const submit = (user, data) => setDoc(doc(db(user), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/n1'), { ...mark(user), ...data });
    const open = { categoryId: 'open' };
    await assertSucceeds(submit('req', { ...open, createdBy: 'req', status: 'pending' }));
    await assertFails(submit('req', { ...open, createdBy: 'other', status: 'pending' }));
    await assertFails(submit('req', { ...open, createdBy: 'req', status: 'approved' }));
    await assertFails(submit('view', { ...open, createdBy: 'view', status: 'pending' }));
    await assertFails(submit('req', { createdBy: 'req', status: 'pending' })); // no category
    await assertFails(setDoc(doc(db('req'), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/n2'), { createdBy: 'req', status: 'pending' })); // unstamped
    await assertFails(setDoc(doc(db('req'), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1'), { createdBy: 'req', status: 'pending' }));
 });

  it('issue request decide: approvers decide pending requests, decision fields only', async () => {
    const decide = (user, data, path = 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1') => updateDoc(doc(db(user), path), { ...mark(user), ...data });
    const decision = { status: 'approved', approval: { performedBy: 'apr' }, updatedAt: 1 };
    await assertFails(decide('req', decision));
    await assertFails(decide('apr', { ...decision, approval: { performedBy: 'someone' } }));
    await assertFails(decide('apr', { ...decision, createdBy: 'apr' }));
    await assertFails(decide('apr', { ...decision, status: 'issued' }));
    await assertSucceeds(decide('apr', decision));
    await assertFails(decide('apr', { ...decision, status: 'rejected' }));
 });

  it('issue requests of a category: only its requester roles submit, only its approvers decide', async () => {
    const submit = (user, claims) => setDoc(doc(db(user, claims), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/g2'),
      { ...mark(user), categoryId: 'gated', createdBy: user, status: 'pending' });
    await assertFails(submit('req', { ...staff, roleIds: [6] }));
    await assertSucceeds(submit('req', { ...staff, roleIds: [5] }));
    const decide = (user, claims) => updateDoc(doc(db(user, claims), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/g1'),
      { ...mark(user), status: 'approved', approval: { performedBy: user }, updatedAt: 1 });
    await assertFails(decide('other', { ...staff, roleIds: [8] })); // role 8 is narrowed to 'picked'
    await assertFails(decide('other', { ...staff, roleIds: [5] }));
    await assertFails(decide('req', { ...staff, roleIds: [7] })); // the requester cannot decide their own
    await assertSucceeds(decide('picked', { ...staff, roleIds: [] }));
  });

  it('issue requests of a category: everyone in an approving role with nobody picked decides', async () => {
    await assertSucceeds(updateDoc(doc(db('anyone', { ...staff, roleIds: [7] }), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/g1'),
      { ...mark('anyone'), status: 'rejected', approval: { performedBy: 'anyone' }, updatedAt: 1 }));
  });

  it('issue requests: requester sees own, approvers see the branch', async () => {
    await assertSucceeds(getDoc(doc(db('req'), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1')));
    await assertSucceeds(getDoc(doc(db('apr'), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1')));
    await assertSucceeds(getDoc(doc(db('view'), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1')));
    await assertFails(getDoc(doc(db('2', parent), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1')));
    await assertSucceeds(getDocs(query(collection(db('req'), 'orgs/8/zones/147/branches/427/inventoryIssueRequests'), where('createdBy', '==', 'req'))));
    await assertFails(setDoc(doc(db('req'), 'orgs/8/zones/147/branches/427/inventoryIssueRequests/r1'), { status: 'approved' }));
 });

  it('overview stats: readable by roles with an overview tile, never writable', async () => {
    const stats = 'orgs/8/zones/147/branches/427/inventoryStats/overall';
    await env.withSecurityRulesDisabled((context) => setDoc(doc(context.firestore(), stats), { items: 1 }));
    await assertSucceeds(getDoc(doc(db('view'), stats)));
    await assertSucceeds(getDoc(doc(db('apr'), stats)));
    await assertFails(getDoc(doc(db('req', parent), stats)));
    await assertFails(setDoc(doc(db('view'), stats), { items: 2 }));
    await assertFails(setDoc(doc(db('op'), stats), { items: 2 }));
 });

  it('requesters can browse items and stores to build a request', async () => {
    await assertSucceeds(getDoc(doc(db('req'), 'orgs/8/zones/147/branches/427/inventoryItems/i')));
    await assertSucceeds(getDoc(doc(db('req'), 'orgs/8/zones/147/branches/427/inventoryStores/s31')));
 });
});

describe('library (staff gate)', () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/4'), { permissions: [] });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/parent-1'), { permissions: [] });
      for (const collectionName of ['libraries', 'libraryCategories', 'libraryCatalogue', 'libraryCopies', 'libraryBooks', 'libraryMembers', 'libraryBorrowingPolicies']) await setDoc(doc(firestore, `orgs/8/zones/147/branches/427/${collectionName}/a`), { name: 'a' });
      for (const collectionName of ['libraryLoans', 'libraryFines', 'libraryIncidents']) await setDoc(doc(firestore, `orgs/8/zones/147/branches/427/${collectionName}/a`), { personErpId: 501 });
   }),
  );

  it('libraries, categories, catalogue, copies: any staff reads; only libraries and categories are client-writable', async () => {
    for (const documentPath of ['libraries/a', 'libraryCategories/a', 'libraryCatalogue/a', 'libraryCopies/a']) {
      await assertSucceeds(getDoc(doc(db('4'), `orgs/8/zones/147/branches/427/${documentPath}`)));
      await assertFails(getDoc(doc(db('4', { ...staff, branchId: 428 }), `orgs/8/zones/147/branches/427/${documentPath}`)));
   }
    for (const documentPath of ['libraryCatalogue/a', 'libraryCopies/a'])
      await assertFails(setDoc(doc(db('4'), `orgs/8/zones/147/branches/427/${documentPath}`), { name: 'x' }));
 });

  it('titles, copies and acquisitions are deleted only by the library.book.delete callable, never by a client', async () => {
    for (const documentPath of ['libraryCatalogue/a', 'libraryCopies/a', 'libraryBooks/a'])
      await assertFails(deleteDoc(doc(db('4'), `orgs/8/zones/147/branches/427/${documentPath}`)));
 });

  it('books, members and policies: staff read, never writable', async () => {
    for (const documentPath of ['libraryBooks/a', 'libraryMembers/a', 'libraryBorrowingPolicies/a']) {
      await assertSucceeds(getDoc(doc(db('4'), `orgs/8/zones/147/branches/427/${documentPath}`)));
      await assertFails(getDoc(doc(db('4', { ...staff, branchId: 428 }), `orgs/8/zones/147/branches/427/${documentPath}`)));
      // Members are touched by circulation (name, counters), so only the others are closed to a plain write.
      if (documentPath !== 'libraryMembers/a') await assertFails(setDoc(doc(db('4'), `orgs/8/zones/147/branches/427/${documentPath}`), { name: 'x' }));
   }
 });

  it('loans, fines, incidents: staff or the borrower read; nobody writes', async () => {
    for (const collectionName of ['libraryLoans', 'libraryFines', 'libraryIncidents']) {
      const path = `orgs/8/zones/147/branches/427/${collectionName}/a`;
      await assertSucceeds(getDoc(doc(db('4'), path)));
      await assertFails(getDoc(doc(db('4', { ...staff, branchId: 428 }), path)));
      await assertSucceeds(getDoc(doc(db('parent-1', parent), path)));
      await assertFails(getDoc(doc(db('parent-1', { ...parent, wardStudentIds: [999] }), path)));
      await assertFails(setDoc(doc(db('4'), path), { status: 'x' }));
   }
 });

  it('fines: the dashboard outstanding sum over the branch is allowed', async () => {
    const fines = collection(db('4'), 'orgs/8/zones/147/branches/427/libraryFines');
    await assertSucceeds(getDocs(query(fines, where('status', 'in', ['outstanding', 'partially_paid']))));
    await assertSucceeds(getAggregateFromServer(query(fines, where('status', 'in', ['outstanding', 'partially_paid'])), { total: sum('outstanding') }));
 });

  it('a parent browses the catalogue only, reads their ward\'s membership, and writes nothing', async () => {
    for (const documentPath of ['libraries/a', 'libraryCategories/a', 'libraryCatalogue/a'])
      await assertSucceeds(getDoc(doc(db('parent-1', parent), `orgs/8/zones/147/branches/427/${documentPath}`)));
    for (const documentPath of ['libraryCopies/a', 'libraryBooks/a', 'libraryBorrowingPolicies/a', 'libraryMembers/a'])
      await assertFails(getDoc(doc(db('parent-1', parent), `orgs/8/zones/147/branches/427/${documentPath}`)));
    await env.withSecurityRulesDisabled((context) => setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/libraryMembers/501'), { personErpId: 501 }));
    await assertSucceeds(getDoc(doc(db('parent-1', parent), 'orgs/8/zones/147/branches/427/libraryMembers/501')));
    await assertFails(getDoc(doc(db('parent-1', { ...parent, branchId: 428 }), 'orgs/8/zones/147/branches/427/libraryCatalogue/a')));
    await assertFails(setDoc(doc(db('parent-1', parent), 'orgs/8/zones/147/branches/427/libraries/a'), { name: 'x' }));
 });
});

describe('library client writes (no callable)', () => {
  const title = { title: 'Wings of Fire', authors: ['Kalam'], categoryId: 'cat', identityKey: 'bib:x', status: 'active', createdBy: '4' };
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/4'), { permissions: [] });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryCategories/cat'), { name: 'General' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraries/main'), { status: 'active' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraries/junior'), { campusId: 32, status: 'active' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraries/other'), { status: 'inactive' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryCatalogue/t1'), { ...title, createdBy: '9' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryCopies/c1'), { libraryId: 'main', status: 'available', condition: 'good', shelf: null, remarks: null });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryCopies/c2'), { libraryId: 'main', status: 'issued', condition: 'good', shelf: null, remarks: null });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryMembers/501'), { campusIds: [31], blocked: false });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryMembers/502'), { campusIds: [31, 32], blocked: false });
   }),
  );
  const parent = { orgId: 8, zoneId: 147, branchId: 427, personType: 'parent' };

  it('titles: staff create / edit / deactivate, always stamped; and parents fail', async () => {
    const created = { ...title, lastWrite: stamp('libraryCatalogue.create') };
    await assertSucceeds(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCatalogue/t2'), created));
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCatalogue/t3'), { ...title })); // no stamp
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCatalogue/t3'), { ...created, lastWrite: stamp('libraryCatalogue.create', 'someone-else') }));
    await assertFails(setDoc(doc(db('p', parent), 'orgs/8/zones/147/branches/427/libraryCatalogue/t3'), created));
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCatalogue/t1'), { title: 'New', identityKey: 'bib:y', lastWrite: stamp('libraryCatalogue.update') }));
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCatalogue/t1'), { status: 'inactive', lastWrite: stamp('libraryCatalogue.status') }));
 });

  it('adding copies: the acquisition record and its copies in one write; never overwrites a copy', async () => {
    const base = 'orgs/8/zones/147/branches/427';
    const add = (barcodes, { bookId = 'b1', libraryId = 'main', catalogueId = 't1', bookBarcodes = barcodes, copy = {}, uid = '4', claims } = {}) => {
      const firestore = db(uid, claims);
      const batch = writeBatch(firestore);
      for (const barcode of barcodes)
        batch.set(doc(firestore, `${base}/libraryCopies/${barcode}`), { catalogueId, libraryId, barcode, bookId, status: 'available', activeLoanId: null, createdBy: uid, ...copy });
      batch.set(doc(firestore, `${base}/libraryBooks/${bookId}`), { catalogueId, libraryId, quantity: bookBarcodes.length, barcodes: bookBarcodes, createdBy: uid, lastWrite: stamp('libraryBook.create', uid) });
      return batch.commit();
    };
    const many = Array.from({ length: 200 }, (_, index) => `BULK-${index}`);
    await assertSucceeds(add(many));
    await assertFails(add(['c1'], { bookId: 'b2' })); // existing copy
    await assertFails(add(['n1'], { bookId: 'b3', bookBarcodes: ['n9'] })); // copy not on the record
    await assertFails(add(['n1'], { bookId: 'b4', copy: { status: 'issued' } }));
    await assertFails(add(['n1'], { bookId: 'b5', libraryId: 'other' })); // inactive library
    await assertFails(add(['n1'], { bookId: 'b6', catalogueId: 'missing' }));
    await assertFails(add(['n1'], { bookId: 'b7', claims: parent, uid: 'p' }));
    await assertFails(add(['n1'], { bookId: 'b1' })); // record already exists
    // A copy alone, without its acquisition record in the same write.
    await assertFails(setDoc(doc(db('4'), `${base}/libraryCopies/n2`), { catalogueId: 't1', libraryId: 'main', barcode: 'n2', bookId: 'b1', status: 'available', activeLoanId: null, createdBy: '4' }));
 });

  it('items: the type is fixed once created', async () => {
    const item = doc(db('1'), 'orgs/8/zones/147/branches/427/inventoryItems/typed');
    await assertSucceeds(setDoc(item, { storeId: 's31', name: 'Pen', tracking: 'batch' }));
    await assertSucceeds(updateDoc(item, { name: 'Blue pen' }));
    await assertFails(updateDoc(item, { tracking: 'asset' }));
  });

  it('items and categories: the store is fixed once created, even for an admin', async () => {
    for (const path of ['inventoryItems/fixed', 'inventoryCategories/fixed']) {
      const master = doc(db('1'), `orgs/8/zones/147/branches/427/${path}`);
      await assertSucceeds(setDoc(master, { storeId: 's31', name: 'Pen' }));
      await assertSucceeds(updateDoc(master, { name: 'Blue pen' }));
      await assertSucceeds(updateDoc(master, { storeId: 's31', name: 'Red pen' }));
      await assertFails(updateDoc(master, { storeId: 's32' }));
      await assertFails(updateDoc(master, { storeId: deleteField() }));
      await assertSucceeds(deleteDoc(master));
    }
  });

  it('bulk imports: own running import tags titles, copies and records; the tags never change afterwards', async () => {
    const base = 'orgs/8/zones/147/branches/427';
    const record = { fileName: 'books.xlsx', libraryId: 'main', status: 'running', createdBy: '4', createdAt: serverTimestamp() };
    await assertSucceeds(setDoc(doc(db('4'), `${base}/libraryImports/i1`), record));
    await assertFails(setDoc(doc(db('4'), `${base}/libraryImports/i2`), { ...record, status: 'done' }));
    await assertFails(setDoc(doc(db('4'), `${base}/libraryImports/i2`), { ...record, titlesCreated: 5 }));
    await assertFails(setDoc(doc(db('4'), `${base}/libraryImports/i2`), { ...record, libraryId: 'other' })); // inactive
    await assertFails(setDoc(doc(db('p', parent), `${base}/libraryImports/i2`), record));
    await assertFails(updateDoc(doc(db('4'), `${base}/libraryImports/i1`), { status: 'done' }));
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), `${base}/libraryImports/theirs`), { ...record, createdBy: '9' }));

    const created = { ...title, lastWrite: stamp('libraryCatalogue.create') };
    await assertSucceeds(setDoc(doc(db('4'), `${base}/libraryCatalogue/i1t`), { ...created, importId: 'i1' }));
    await assertFails(setDoc(doc(db('4'), `${base}/libraryCatalogue/x1`), { ...created, importId: 'theirs' }));
    await assertFails(setDoc(doc(db('4'), `${base}/libraryCatalogue/x2`), { ...created, importId: 'missing' }));
    await assertFails(setDoc(doc(db('4'), `${base}/libraryCatalogue/x3`), { ...created, importFinishedBy: 'i1' }));
    await assertFails(updateDoc(doc(db('4'), `${base}/libraryCatalogue/t1`), { importFinishedBy: 'i1', lastWrite: stamp('libraryCatalogue.update') }));
    await assertFails(updateDoc(doc(db('4'), `${base}/libraryCatalogue/i1t`), { importId: 'i9', lastWrite: stamp('libraryCatalogue.update') }));
    await assertSucceeds(updateDoc(doc(db('4'), `${base}/libraryCatalogue/i1t`), { title: 'Edited', lastWrite: stamp('libraryCatalogue.update') }));

    const add = (barcode, bookId, { copyImport = 'i1', bookImport = 'i1', libraryId = 'main' } = {}) => {
      const firestore = db('4');
      const batch = writeBatch(firestore);
      batch.set(doc(firestore, `${base}/libraryCopies/${barcode}`), { catalogueId: 't1', libraryId, barcode, bookId, status: 'available', activeLoanId: null, createdBy: '4', importId: copyImport });
      batch.set(doc(firestore, `${base}/libraryBooks/${bookId}`), { catalogueId: 't1', libraryId, quantity: 1, barcodes: [barcode], createdBy: '4', importId: bookImport, lastWrite: stamp('libraryBook.create') });
      return batch.commit();
    };
    await assertSucceeds(add('i1c', 'i1b'));
    await assertFails(add('x4', 'xb4', { copyImport: 'theirs', bookImport: 'theirs' }));
    await assertFails(add('x5', 'xb5', { copyImport: 'i1', bookImport: 'theirs' })); // copy and record disagree
    await assertFails(add('x6', 'xb6', { libraryId: 'junior' })); // not the import's library
    await assertFails(updateDoc(doc(db('4'), `${base}/libraryCopies/c1`), { condition: 'fair', shelf: null, remarks: null, importFinishedBy: 'i1', lastWrite: stamp('libraryCopy.update') }));
 });

  it('title keys: create-only (never overwritten), readable and deletable, library keys only', async () => {
    const key = { keyType: 'libraryTitle', value: 'bib:x', documentPath: 'libraryCatalogue/t1' };
    await assertSucceeds(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/uniqueKeys/libraryTitle_bib%3Ax'), key));
    await assertSucceeds(getDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/uniqueKeys/libraryTitle_bib%3Ax')));
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/uniqueKeys/libraryTitle_bib%3Ax'), { ...key, documentPath: 'libraryCatalogue/t9' }));
    await assertSucceeds(deleteDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/uniqueKeys/libraryTitle_bib%3Ax')));
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/uniqueKeys/inventoryItem_x'), { keyType: 'inventoryItem' }));
    await assertFails(setDoc(doc(db('p', parent), 'orgs/8/zones/147/branches/427/uniqueKeys/libraryTitle_z'), key));
 });

  it('copies: stamped edit by staff only', async () => {
    const edit = { condition: 'fair', shelf: 'A-3', remarks: null, lastWrite: stamp('libraryCopy.update') };
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCopies/c1'), edit));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCopies/c1'), { condition: 'fair', shelf: null, remarks: null })); // unstamped
    await assertFails(updateDoc(doc(db('p', parent), 'orgs/8/zones/147/branches/427/libraryCopies/c1'), edit));
 });

  it('copies: stamped status change to a known status', async () => {
    const path = 'orgs/8/zones/147/branches/427/libraryCopies/c1';
    await assertSucceeds(updateDoc(doc(db('4'), path), { status: 'damaged', lastWrite: stamp('libraryCopy.status') }));
    await assertFails(updateDoc(doc(db('4'), path), { status: 'bogus', lastWrite: stamp('libraryCopy.status') }));
  });


  it('policies: stamped create on an active library; library, person type and campus fixed', async () => {
    await env.withSecurityRulesDisabled((context) => setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p1'), { libraryId: 'main', memberType: 'STUDENT', status: 'active' }));
    const policy = (libraryId, campusId, action = 'libraryPolicy.create', by = '4') => ({ libraryId, campusId, memberType: 'STUDENT', status: 'active', createdBy: by, lastWrite: stamp(action) });
    await assertSucceeds(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p2'), policy('main', 31)));
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p3'), { ...policy('main', 31), lastWrite: null })); // unstamped
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p3'), policy('other', 31))); // inactive library
    await assertFails(setDoc(doc(db('p', parent), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p3'), policy('main', 31, 'libraryPolicy.create', 'p')));
    const edit = (extra) => ({ libraryId: 'main', memberType: 'STUDENT', maxBooks: 3, lastWrite: stamp('libraryPolicy.update'), ...extra });
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p1'), edit({})));
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p1'), { status: 'inactive', lastWrite: stamp('libraryPolicy.status') }));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p1'), edit({ memberType: 'EMPLOYEE' })));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryBorrowingPolicies/p1'), edit({ libraryId: 'other' })));
 });

  it('circulation: stamped loans, narrow copy / member edits, fines and incidents', async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryLoans/l1'), { status: 'active' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/libraryLoans/l2'), { status: 'returned' });
   });
    const loan = { status: 'active', issuedBy: '4', lastWrite: stamp('libraryLoan.issue') };
    await assertSucceeds(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryLoans/l3'), loan));
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryLoans/l4'), { ...loan, lastWrite: null }));
    await assertFails(setDoc(doc(db('p', parent), 'orgs/8/zones/147/branches/427/libraryLoans/l4'), loan));
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryLoans/l1'), { status: 'returned', lastWrite: stamp('libraryLoan.return') }));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryLoans/l2'), { status: 'active', lastWrite: stamp('libraryLoan.renew') })); // not active
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryLoans/l3'), { status: 'active', lastWrite: stamp('libraryLoan.issue') })); // wrong action
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCopies/c1'), { status: 'issued', activeLoanId: 'l3' }));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCopies/c1'), { status: 'in_transit' }));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCopies/c1'), { status: 'lost', libraryId: 'junior' }));
    const member = { memberType: 'STUDENT', personErpId: 777, activeLoans: 1, blocked: false, createdBy: '4' };
    await assertSucceeds(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryMembers/777'), member));
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryMembers/778'), { ...member, blocked: true }));
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryMembers/501'), { activeLoans: 2, name: 'A' }));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryMembers/501'), { memberType: 'EMPLOYEE' }));
    const fine = { status: 'outstanding', createdBy: '4' };
    await assertSucceeds(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryFines/l1__overdue'), fine));
    await assertFails(setDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryFines/x'), { ...fine, status: 'paid' }));
    const settle = (extra, action = 'libraryFine.waive') => ({ waived: 5, outstanding: 5, status: 'partially_paid', lastWrite: stamp(action), ...extra });
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryFines/l1__overdue'), settle({})));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryFines/l1__overdue'), settle({ paid: 5 }, 'libraryFine.setPayment')));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryFines/l1__overdue'), settle({}, 'libraryFine.other')));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryFines/l1__overdue'), settle({ amount: 1 }))); // amount is fixed
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryFines/l1__overdue'), { waived: 5 })); // unstamped
    await assertFails(updateDoc(doc(db('p', parent), 'orgs/8/zones/147/branches/427/libraryFines/l1__overdue'), settle({})));
    await assertSucceeds(addDoc(collection(db('4'), 'orgs/8/zones/147/branches/427/libraryIncidents'), { status: 'open', createdBy: '4' }));
    await env.withSecurityRulesDisabled((context) => setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/libraryIncidents/i1'), { status: 'open' }));
    const resolve = (extra) => ({ status: 'resolved', resolution: 'repaired', charge: 0, lastWrite: stamp('libraryIncident.resolve'), ...extra });
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryIncidents/i1'), resolve({})));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryIncidents/i1'), resolve({}))); // no longer open
    await env.withSecurityRulesDisabled((context) => setDoc(doc(context.firestore(), 'orgs/8/zones/147/branches/427/libraryIncidents/i2'), { status: 'open', barcode: 'c1' }));
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryIncidents/i2'), resolve({ barcode: 'c9' }))); // identity is fixed
    await assertFails(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryIncidents/i2'), resolve({ lastWrite: null })));
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryCopies/c1'), { status: 'withdrawn' }));
 });

  it('members: manual block and unblock, staff block and unblock', async () => {
    const block = { blocked: true, blockedBy: 'manual', blockReason: 'Misconduct', lastWrite: stamp('libraryMember.block') };
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryMembers/501'), block));
    await assertSucceeds(updateDoc(doc(db('4'), 'orgs/8/zones/147/branches/427/libraryMembers/501'), { blocked: false, blockedBy: null, blockReason: null, lastWrite: stamp('libraryMember.block') }));
    await assertFails(updateDoc(doc(db('p', parent), 'orgs/8/zones/147/branches/427/libraryMembers/501'), block));
 });
});

describe('devices', () => {
  const token = { token: 'abc', platform: 'android', app: 'icueadmin', updatedAt: new Date() };

  it('owner manages own tokens with the allowed shape', async () => {
    await assertSucceeds(setDoc(doc(db('1'), 'devices/1/tokens/h1'), token));
    await assertSucceeds(getDoc(doc(db('1'), 'devices/1/tokens/h1')));
    await assertSucceeds(deleteDoc(doc(db('1'), 'devices/1/tokens/h1')));
    await assertFails(setDoc(doc(db('1'), 'devices/1/tokens/h2'), { ...token, extra: 1 }));
    await assertFails(setDoc(doc(db('1'), 'devices/1/tokens/h3'), { ...token, token: 5 }));
 });

  it('nobody else touches them', async () => {
    await assertFails(getDoc(doc(db('1'), 'devices/2/tokens/t')));
    await assertFails(deleteDoc(doc(db('1'), 'devices/2/tokens/t')));
    await assertFails(setDoc(doc(db('1'), 'devices/2/tokens/h'), token));
    await assertFails(setDoc(doc(anon(), 'devices/1/tokens/h'), token));
 });

  it('device doc holds only mute', async () => {
    await assertSucceeds(setDoc(doc(db('1'), 'devices/1'), { mute: { 'inventory.lowStock': true } }));
    await assertFails(setDoc(doc(db('1'), 'devices/1'), { mute: {}, permissions: ['x'] }));
    await assertFails(setDoc(doc(db('1'), 'devices/2'), { mute: {} }));
 });
});

describe('storage', () => {
  const storageFor = (uid, claims = staff) => env.authenticatedContext(uid, claims).storage();
  const path = 'orgs/8/zones/147/branches/427/inv/inventoryItems/i1/a.png';

  it('reads need same school and module view permission', async () => {
    await assertSucceeds(getBytes(ref(storageFor('1'), path)));
    await assertFails(getBytes(ref(storageFor('nostaff', parent), path)));
    await assertFails(getBytes(ref(storageFor('1', { ...staff, branchId: 428 }), path)));
    await assertFails(getBytes(ref(env.unauthenticatedContext().storage(), path)));
 });

  it('writes are denied until upload registration exists', async () => {
    await assertFails(uploadString(ref(storageFor('1'), 'orgs/8/zones/147/branches/427/inv/inventoryItems/i1/b.png'), 'x'));
 });
});

describe('purchase requests', () => {
  const base = 'orgs/8/zones/147/branches/427';
  const manager = { ...staff, roleIds: [44], personErpId: 4401 };
  const request = (user, extra = {}) => ({ storeId: 'lab', status: 'open', number: 'PR/1', createdBy: user, ...mark(user), ...extra });
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, `${base}/inventoryStores/lab`), { status: 'active', managerId: '4401' });
      await setDoc(doc(firestore, `${base}/inventoryStores/sports`), { status: 'active', managerId: '4402' });
      await setDoc(doc(firestore, `${base}/inventoryPurchaseRequests/open`), { storeId: 'lab', status: 'open', number: 'PR/1', createdBy: '1' });
      await setDoc(doc(firestore, `${base}/inventoryPurchaseRequests/sports`), { storeId: 'sports', status: 'open', number: 'PR/2', createdBy: '1' });
      await setDoc(doc(firestore, `${base}/inventoryPurchaseRequests/done`), { storeId: 'lab', status: 'received', number: 'PR/3', createdBy: '1' });
      await setDoc(doc(firestore, `${base}/inventoryItems/i`), { name: 'i' });
    }),
  );

  it('staff read them; parents and other branches do not', async () => {
    const read = (userId, claims) => getDoc(doc(db(userId, claims), `${base}/inventoryPurchaseRequests/open`));
    await assertSucceeds(read('2'));
    await assertFails(read('nostaff-ven'));
    await assertFails(read('2', { ...staff, branchId: 428 }));
  });

  it('are created open, stamped, by the creator, in their store', async () => {
    await assertSucceeds(setDoc(doc(db('2'), `${base}/inventoryPurchaseRequests/c1`), request('2')));
    await assertFails(setDoc(doc(db('2'), `${base}/inventoryPurchaseRequests/c2`), { ...request('2'), lastWrite: null })); // unstamped
    await assertFails(setDoc(doc(db('2'), `${base}/inventoryPurchaseRequests/c3`), request('2', { status: 'received' })));
    await assertFails(setDoc(doc(db('2'), `${base}/inventoryPurchaseRequests/c4`), request('2', { createdBy: '3' })));
    await assertSucceeds(setDoc(doc(db('4401', manager), `${base}/inventoryPurchaseRequests/c5`), request('4401')));
    await assertFails(setDoc(doc(db('4401', manager), `${base}/inventoryPurchaseRequests/c6`), request('4401', { storeId: 'sports' })));
  });

  it('change only while open, in their store, keeping store and number', async () => {
    const change = (id, data, user = '2', claims = staff) =>
      updateDoc(doc(db(user, claims), `${base}/inventoryPurchaseRequests/${id}`), { ...mark(user), ...data });
    await assertSucceeds(change('open', { status: 'partially_received' }));
    await assertFails(change('done', { status: 'closed' }));
    await assertFails(change('open', { storeId: 'sports' }));
    await assertFails(change('open', { number: 'PR/9' }));
    await assertFails(updateDoc(doc(db('2'), `${base}/inventoryPurchaseRequests/open`), { status: 'closed' })); // unstamped
    await assertSucceeds(change('open', { status: 'closed' }, '4401', manager));
    await assertFails(change('sports', { status: 'closed' }, '4401', manager));
  });

  it('staff can browse items', async () => {
    await assertSucceeds(getDoc(doc(db('2'), 'orgs/8/zones/147/branches/427/inventoryItems/i')));
 });
});

describe('assets and maintenance (Inv-6)', () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      const access = (permissions) => ({ permissions });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/view'), access(['inventory.assets.view']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/none'), access(['inventory.stock.view']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryAssets/a1'), { status: 'available' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryAssets/a1/history/h1'), { type: 'registered' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryMaintenanceJobs/m1'), { assetId: 'a1' });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryAssetAssignments/g1'), { assetId: 'a1', personErpId: 884 });
   }),
  );

  it('asset viewers read; others and every write are denied', async () => {
    for (const path of ['inventoryAssets/a1', 'inventoryAssets/a1/history/h1', 'inventoryMaintenanceJobs/m1']) {
      await assertSucceeds(getDoc(doc(db('view'), `orgs/8/zones/147/branches/427/${path}`)));
   }
    await assertSucceeds(getDoc(doc(db('view'), 'orgs/8/zones/147/branches/427/inventoryAssetAssignments/g1')));
    await assertFails(getDoc(doc(db('none', parent), 'orgs/8/zones/147/branches/427/inventoryAssets/a1')));
    await assertFails(setDoc(doc(db('nostaff-view'), 'orgs/8/zones/147/branches/427/inventoryAssets/a1'), { status: 'lost' }));
    await assertFails(setDoc(doc(db('nostaff-view'), 'orgs/8/zones/147/branches/427/inventoryMaintenanceJobs/m1'), { cost: 0 }));
 });

  it('a custodian reads their own assignment only', async () => {
    await assertSucceeds(getDoc(doc(db('none'), 'orgs/8/zones/147/branches/427/inventoryAssetAssignments/g1'))); // personErpId 884
    await assertFails(getDoc(doc(db('nostaff-none', { orgId: 8, zoneId: 147, branchId: 427, personType: 'parent', personErpId: 1 }), 'orgs/8/zones/147/branches/427/inventoryAssetAssignments/g1')));
    await assertFails(getDoc(doc(db('nostaff-none'), 'orgs/8/zones/147/branches/427/inventoryAssets/a1')));
 });
});

describe('reports (Inv-7)', () => {
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      const access = (permissions) => ({ permissions });
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/count'), access(['inventory.stock.view', 'inventory.stock.operate']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/stock'), access(['inventory.stock.view']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/userAccess/rep'), access(['inventory.reports.view']));
      await setDoc(doc(firestore, 'orgs/8/zones/147/branches/427/inventoryPurchaseRequests/pr1'), { createdBy: 'x' });
   }),
  );

  it('report viewers read the branch records of every report collection', async () => {
    await assertSucceeds(getDoc(doc(db('rep'), 'orgs/8/zones/147/branches/427/inventoryPurchaseRequests/pr1')));
    await assertFails(getDoc(doc(db('stock', parent), 'orgs/8/zones/147/branches/427/inventoryPurchaseRequests/pr1')));
 });
});

describe('library scope: a librarian works only in their assigned libraries', () => {
  const base = 'orgs/8/zones/147/branches/427';
  const librarian = { ...staff, roleIds: [43], personErpId: 4301 };
  const admin = { ...staff, roleIds: [4, 43], personErpId: 1 };
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, `${base}/libraries/main`), { status: 'active', librarianId: '4301' });
      await setDoc(doc(firestore, `${base}/libraries/junior`), { status: 'active', librarianId: '4304' });
      await setDoc(doc(firestore, `${base}/libraryLoans/mine`), { status: 'active', libraryId: 'main' });
      await setDoc(doc(firestore, `${base}/libraryLoans/theirs`), { status: 'active', libraryId: 'junior' });
    }),
  );

  it('reads only their own libraries (the query filters on librarianId); admins read all', async () => {
    await assertSucceeds(getDocs(query(collection(db('4301', librarian), `${base}/libraries`), where('librarianId', '==', '4301'))));
    await assertFails(getDocs(collection(db('4301', librarian), `${base}/libraries`)));
    await assertFails(getDoc(doc(db('4301', librarian), `${base}/libraries/junior`)));
    await assertSucceeds(getDocs(collection(db('1', admin), `${base}/libraries`)));
  });

  it('cannot edit libraries; works loans only in their own library', async () => {
    await assertFails(updateDoc(doc(db('4301', librarian), `${base}/libraries/main`), { name: 'x' }));
    await assertSucceeds(updateDoc(doc(db('1', admin), `${base}/libraries/main`), { name: 'x' }));
    const mark = (action) => stamp(action, '4301');
    await assertSucceeds(updateDoc(doc(db('4301', librarian), `${base}/libraryLoans/mine`), { status: 'returned', lastWrite: mark('libraryLoan.return') }));
    await assertFails(updateDoc(doc(db('4301', librarian), `${base}/libraryLoans/theirs`), { status: 'returned', lastWrite: mark('libraryLoan.return') }));
  });
});

describe('inventory scope: a store manager works only in their assigned stores', () => {
  const base = 'orgs/8/zones/147/branches/427';
  const manager = { ...staff, roleIds: [44], personErpId: 4401 };
  const admin = { ...staff, roleIds: [4, 44], personErpId: 1 };
  const mark = (user) => stamp('inventoryIssue.create', user);
  beforeEach(() =>
    env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      await setDoc(doc(firestore, `${base}/inventoryStores/lab`), { status: 'active', managerId: '4401' });
      await setDoc(doc(firestore, `${base}/inventoryStores/sports`), { status: 'active', managerId: '4402' });
      await setDoc(doc(firestore, `${base}/inventoryItems/pen`), { storeId: 'lab', name: 'Pen' });
      await setDoc(doc(firestore, `${base}/inventoryItems/ball`), { storeId: 'sports', name: 'Ball' });
      await setDoc(doc(firestore, `${base}/inventoryBalances/mine`), { storeId: 'lab' });
      await setDoc(doc(firestore, `${base}/inventoryBalances/theirs`), { storeId: 'sports' });
      await setDoc(doc(firestore, `${base}/inventoryCategories/open`), { name: 'Open' });
      await setDoc(doc(firestore, `${base}/inventoryIssueRequests/mine`), { storeId: 'lab', status: 'pending', createdBy: 'req', categoryId: 'open' });
      await setDoc(doc(firestore, `${base}/inventoryIssueRequests/theirs`), { storeId: 'sports', status: 'pending', createdBy: 'req', categoryId: 'open' });
    }),
  );

  it('reads only their own stores (the query filters on managerId); admins read all', async () => {
    await assertSucceeds(getDocs(query(collection(db('4401', manager), `${base}/inventoryStores`), where('managerId', '==', '4401'))));
    await assertFails(getDocs(collection(db('4401', manager), `${base}/inventoryStores`)));
    await assertFails(getDoc(doc(db('4401', manager), `${base}/inventoryStores/sports`)));
    await assertSucceeds(getDocs(collection(db('1', admin), `${base}/inventoryStores`)));
  });

  it('cannot create or edit a store; edits items only in their own store', async () => {
    await assertFails(setDoc(doc(db('4401', manager), `${base}/inventoryStores/new`), { name: 'x', managerId: '4401' }));
    await assertSucceeds(setDoc(doc(db('1', admin), `${base}/inventoryStores/new`), { name: 'x', managerId: '4401' }));
    await assertFails(updateDoc(doc(db('4401', manager), `${base}/inventoryStores/lab`), { name: 'x' }));
    await assertSucceeds(updateDoc(doc(db('1', admin), `${base}/inventoryStores/lab`), { name: 'x' }));
    await assertSucceeds(updateDoc(doc(db('4401', manager), `${base}/inventoryItems/pen`), { name: 'Pencil' }));
    await assertFails(updateDoc(doc(db('4401', manager), `${base}/inventoryItems/ball`), { name: 'Bat' }));
    await assertFails(setDoc(doc(db('4401', manager), `${base}/inventoryItems/new`), { storeId: 'sports', name: 'Bat' }));
    await assertSucceeds(setDoc(doc(db('4401', manager), `${base}/inventoryItems/new`), { storeId: 'lab', name: 'Ink' }));
  });

  it('moves stock only in their own store', async () => {
    await assertSucceeds(updateDoc(doc(db('4401', manager), `${base}/inventoryBalances/mine`), { quantity: 1 }));
    await assertFails(updateDoc(doc(db('4401', manager), `${base}/inventoryBalances/theirs`), { quantity: 1 }));
    await assertFails(updateDoc(doc(db('4401', manager), `${base}/inventoryBalances/mine`), { storeId: 'sports' }));
    const adjustment = (store) => ({ storeId: store, createdBy: '4401', lastWrite: mark('4401') });
    await assertSucceeds(setDoc(doc(db('4401', manager), `${base}/inventoryAdjustments/r1`), adjustment('lab')));
    await assertFails(setDoc(doc(db('4401', manager), `${base}/inventoryAdjustments/r2`), adjustment('sports')));
    await assertSucceeds(setDoc(doc(db('1', admin), `${base}/inventoryAdjustments/r3`), { ...adjustment('sports'), createdBy: '1', lastWrite: mark('1') }));
  });

  it('decides issue requests only for their own store', async () => {
    const decide = (id) => updateDoc(doc(db('4401', manager), `${base}/inventoryIssueRequests/${id}`), {
      status: 'approved', approval: { performedBy: '4401' }, lastWrite: mark('4401'), updatedAt: serverTimestamp(),
    });
    await assertSucceeds(decide('mine'));
    await assertFails(decide('theirs'));
  });
});

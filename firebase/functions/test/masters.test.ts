import { beforeEach, describe, expect, it } from 'vitest';
import { masters } from '../src/inventory/masters';
import { runCallable } from '../src/shared/callable';
import { seedStore } from './fixtures';
import { clearFirestore, db } from './setup';

const BRANCH = 'orgs/8/zones/147/branches/427';
let requestSequence = 0;

const seed = (roleIds: number[] = []) =>
  runCallable(
    masters.seedDefaults,
    { uid: '1', token: { orgId: 8, zoneId: 147, branchId: 427, personType: 'staff', roleIds } },
    { requestId: `req-${String(++requestSequence).padStart(6, '0')}` },
  );

describe('inventory default categories', () => {
  beforeEach(async () => {
    await clearFirestore();
    await db().doc(`${BRANCH}/userAccess/1`).set({});
    await seedStore({ name: 'Main' });
  });

  it('seeds each store once', async () => {
    expect(await seed()).toEqual({ categories: 14 });
    expect(await seed()).toEqual({ categories: 0 });
    await seedStore({ name: 'Lab' });
    expect(await seed()).toEqual({ categories: 14 });
  });

  it('seeds only the stores a store manager manages', async () => {
    await expect(seed([44])).rejects.toMatchObject({ code: 'failed-precondition' });
    const own = await seedStore({ name: 'Lab' });
    await db().doc(`${BRANCH}/inventoryStores/${own.id}`).update({ managerId: '1' });
    expect(await seed([44])).toEqual({ categories: 14 });
  });
});

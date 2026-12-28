import { z } from 'zod';
import { serverTimestamp } from '../shared/firestore';
import { defineCallable, failed } from '../shared/masters';
import { DEFAULT_CATEGORIES } from './defaults';

export const masters = {
  /** Adds the FRS default categories that a store does not have yet: every store, or a store manager's own. Safe to repeat. */
  seedDefaults: defineCallable({
    name: 'inventory.seedDefaults',
    input: z.object({}),
    handler: async (context) => {
      const now = serverTimestamp();
      const stores = (await context.transaction.get(context.coll('inventoryStores'))).docs.filter(
        (store) => !context.assignedStoresOnly || store.data().managerId === context.uid,
      );
      if (stores.length === 0) throw failed('Add a store before adding default categories.');
      const existing = await context.transaction.get(context.coll('inventoryCategories'));
      const existingKeys = new Set(
        existing.docs.map(
          (snapshot) =>
            `${snapshot.data().storeId}/${String(snapshot.data().name).trim().toLowerCase()}`,
        ),
      );
      let categories = 0;
      stores.forEach((store) => {
        DEFAULT_CATEGORIES.forEach((category) => {
          if (existingKeys.has(`${store.id}/${category.name.toLowerCase()}`)) return;
          context.set(context.newDoc('inventoryCategories'), {
            storeId: store.id,
            name: category.name,
            description: null,
            parentId: null,
            status: 'active',
            createdAt: now,
            createdBy: context.uid,
            updatedAt: now,
          });
          categories++;
        });
      });
      context.audit({
        action: 'inventory.seedDefaults',
        documentPath: context.branchPath,
        after: { categories },
      });
      return { categories };
    },
  }),
};

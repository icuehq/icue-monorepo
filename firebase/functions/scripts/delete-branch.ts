/**
 * Permanently deletes everything one branch owns: its documents (with all subcollections) in `(default)`, its
 * text-search mirror in the `search` database, and its files in Storage. There is no undo.
 *
 *   npm run branch:delete -- --project <id> [--write --confirm org/zone/branch]
 *
 * The branch to delete is the BRANCH constant below; edit it for each run.
 *
 * Without --write it only prints what exists. Against the emulators set FIRESTORE_EMULATOR_HOST and
 * FIREBASE_STORAGE_EMULATOR_HOST; otherwise it uses your Application Default Credentials on the real project.
 *
 * The deployed stats triggers react to the deletes and write summary documents back into the branch, so it
 * deletes again until a pass finds nothing. Not touched: `devices/{uid}` and Auth users (keyed by person, not
 * branch). A user of the branch who signs in afterwards recreates their `userAccess` document.
 */
import { setTimeout as sleep } from 'node:timers/promises';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { branchPath } from '../src/shared/branch';
import { SEARCH_DB } from '../src/shared/searchMirror';

/** The branch to delete. */
const BRANCH = { orgId: '131', zoneId: '212', branchId: '562' };

/** How long to let triggers fired by a delete pass finish before looking again. */
const SETTLE_MS = 60_000;
const MAX_PASSES = 5;

const args = process.argv.slice(2);
const option = (name: string) =>
  args.includes(`--${name}`) ? args[args.indexOf(`--${name}`) + 1] : undefined;
const project = option('project');
const write = args.includes('--write');
const branch = `${BRANCH.orgId}/${BRANCH.zoneId}/${BRANCH.branchId}`;
// Exactly three numeric IDs: an empty or partial one must never widen what is deleted.
if (!/^\d+\/\d+\/\d+$/.test(branch))
  throw new Error(`Set all three IDs in BRANCH, got "${branch}".`);
if (!project || (write && option('confirm') !== branch)) {
  console.error(
    'Usage: npm run branch:delete -- --project <id> [--write --confirm org/zone/branch]',
  );
  process.exit(1);
}
const path = branchPath(BRANCH);

initializeApp({ projectId: project, storageBucket: `${project}.firebasestorage.app` });
const databases = { '(default)': getFirestore(), [SEARCH_DB]: getFirestore(SEARCH_DB) };
const bucket = getStorage().bucket();

/** Prints what the branch still holds and returns whether that is anything at all. */
async function report() {
  let found = false;
  for (const [name, db] of Object.entries(databases)) {
    const ref = db.doc(path);
    if ((await ref.get()).exists) {
      console.log(`  ${name}: branch document`);
      found = true;
    }
    for (const collection of await ref.listCollections()) {
      const count = (await collection.count().get()).data().count;
      // A listed collection with no documents of its own still has documents in subcollections.
      console.log(`  ${name}: ${collection.id}: ${count}`);
      found = true;
    }
  }
  const [files] = await bucket.getFiles({ prefix: `${path}/` });
  if (files.length) console.log(`  storage: ${files.length} file(s)`);
  return found || files.length > 0;
}

async function remove() {
  for (const db of Object.values(databases)) await db.recursiveDelete(db.doc(path));
  await bucket.deleteFiles({ prefix: `${path}/` });
}

async function main() {
  console.log(`${project}: ${path}`);
  if (!(await report())) {
    console.log('Nothing to delete.');
    return;
  }
  if (!write) {
    console.log(`Dry run: nothing deleted. To delete permanently: --write --confirm ${branch}`);
    return;
  }

  for (let pass = 1; pass <= MAX_PASSES; pass++) {
    console.log(`Pass ${pass}: deleting…`);
    await remove();
    console.log(`Waiting ${SETTLE_MS / 1000}s for triggers, then checking…`);
    await sleep(SETTLE_MS);
    if (!(await report())) {
      console.log('Done: the branch is empty.');
      return;
    }
  }
  throw new Error(`Data is still being written to ${path} after ${MAX_PASSES} passes.`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

import { getFirestore } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { todayIST, addDays, dayTimestamp, timestampDay } from '../shared/dates';
import { schoolCollection } from '../shared/firestore';
import { post } from '../shared/outbox';
import { forEachBranch } from '../shared/scheduled';
import { finishStaleImports } from './imports';
import { memberTo } from './notify';

/** Daily library job (architecture §5.2): the FRS 11.17 date-driven notifications, then finishing bulk imports a closed browser left running. Posting an existing key is a no-op and finishing is resumable, so reruns are safe. */

const DUE_SOON_DAYS = 2;
/** Notices posted at once: fast for thousands of loans without flooding Firestore. */
const POST_CHUNK = 100;

async function inChunks<T>(items: T[], run: (item: T) => Promise<void>) {
  for (let start = 0; start < items.length; start += POST_CHUNK)
    await Promise.all(items.slice(start, start + POST_CHUNK).map(run));
}

export async function runDailyLibrary(branchPath: string, today = todayIST()): Promise<void> {
  const db = getFirestore();
  const collection = (name: string) => schoolCollection(branchPath, name);

  const soon = await collection('libraryLoans')
    .where('status', '==', 'active')
    .where('dueDate', '>=', dayTimestamp(today))
    .where('dueDate', '<=', dayTimestamp(addDays(today, DUE_SOON_DAYS)))
    .get();
  await inChunks(soon.docs, (snapshot) => {
    const loan = snapshot.data();
    return post(db, branchPath, `library-due-soon__${snapshot.id}`, {
      to: memberTo(loan.memberType, loan.personErpId),
      category: 'library.loan',
      title: 'Book due soon',
      body: `${loan.barcode} is due on ${timestampDay(loan.dueDate)}.`,
      data: { loanId: snapshot.id },
    });
  });

  const overdue = await collection('libraryLoans')
    .where('status', '==', 'active')
    .where('dueDate', '<', dayTimestamp(today))
    .get();
  await inChunks(overdue.docs, (snapshot) => {
    const loan = snapshot.data();
    return post(db, branchPath, `library-overdue__${snapshot.id}__${today}`, {
      to: memberTo(loan.memberType, loan.personErpId),
      category: 'library.loan',
      title: 'Book overdue',
      body: `${loan.barcode} was due on ${timestampDay(loan.dueDate)}. Please return it.`,
      data: { loanId: snapshot.id },
    });
  });

  await finishStaleImports(branchPath);
}

/** 07:00 IST, every school. */
export const dailyLibrary = onSchedule(
  { schedule: '0 7 * * *', timeZone: 'Asia/Kolkata', timeoutSeconds: 540 },
  async () => {
    await forEachBranch(runDailyLibrary);
  },
);

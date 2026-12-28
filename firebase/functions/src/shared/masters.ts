import { type DocumentData } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import type { CallableDef } from './callable';

/** Helpers shared by the inventory and library callables. */

export const defineCallable = <S extends z.ZodType, R>(definition: CallableDef<S, R>) => definition;

export const id = z.string().min(1).max(100);
export const text = (max: number) => z.string().trim().max(max).nullish();
export const optionalText = text(500);
export const money = z.number().min(0).max(100_000_000);

export const failed = (message: string) => new HttpsError('failed-precondition', message);
export const missing = (what: string) =>
  new HttpsError('not-found', `${what} is no longer available. Refresh the page and try again.`);

/** Active, unless it is the value the record already holds (existing records keep deactivated masters). */
export function usable(
  snapshot: { exists: boolean; data(): DocumentData | undefined },
  what: string,
  unchanged: boolean,
) {
  if (!snapshot.exists)
    throw failed(`${what} is no longer available. Refresh the page and try again.`);
  if (!unchanged && snapshot.data()!.status !== 'active')
    throw failed(`${what} is inactive. Activate it or choose another one.`);
  return snapshot.data()!;
}

import type { EntityManager } from '@mikro-orm/postgresql';
import { StorePurchaseSchema } from './billing.entity.js';
import { StoreError, type PlayVerifier } from './store.js';

/** States where the store may still renew or resume: cancelled, expired and revoked ones need nothing. */
const RENEWING = ['active', 'grace', 'on_hold', 'paused'] as const;

/**
 * Stops renewal of a deleted account's Google Play subscriptions, so the person is not charged for
 * Premium they can no longer use. Apple cannot be cancelled server-side (the app warns instead).
 * Run from a job queued with the delete (`auth/deletion-jobs.ts`): a failure is logged as a code word
 * (no token, no id) and thrown after every purchase was tried, so the job retries. The purchase rows
 * stay (they map later refunds and webhooks) and stay owned by the deleted account, so no new account
 * can adopt them.
 */
export async function cancelPlayRenewals(
  play: Pick<PlayVerifier, 'cancelSubscription'>,
  em: EntityManager,
  userId: string,
): Promise<void> {
  const purchases = await em.find(StorePurchaseSchema, { user: userId, platform: 'google', state: { $in: [...RENEWING] } });
  let retry = false;
  for (const purchase of purchases) {
    await play.cancelSubscription(purchase.storePurchaseId).catch((err: unknown) => {
      console.error('play_cancel_failed', { platform: 'google' });
      // `invalid`: Google does not know the token or will not cancel it; asking again cannot help.
      if (!(err instanceof StoreError && err.kind === 'invalid')) retry = true;
    });
  }
  if (retry) throw new Error('play_cancel_failed');
}

import type { androidpublisher_v3 } from '@googleapis/androidpublisher';
import { mapGoogleState } from './states.js';
import { StoreError, type StoreSnapshot } from './store.js';

const ACKNOWLEDGED = 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED';

function toDate(value: string | null | undefined): Date | null {
  if (value === null || value === undefined) return null;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
}

/** Maps a `subscriptionsv2.get` answer to our snapshot. Fails closed on a malformed answer. */
export function mapGoogleSubscription(raw: androidpublisher_v3.Schema$SubscriptionPurchaseV2): StoreSnapshot {
  const item = raw.lineItems?.[0];
  if (item?.productId === undefined || item.productId === null) throw new StoreError('invalid');
  const state = mapGoogleState(raw.subscriptionState);
  return {
    productId: item.productId,
    state,
    /** In grace, Google's `expiryTime` already runs to the end of the grace period. */
    expiresAt: toDate(item.expiryTime),
    accountLink: raw.externalAccountIdentifiers?.obfuscatedExternalAccountId ?? null,
    environment: raw.testPurchase ? 'sandbox' : 'production',
    acknowledged: raw.acknowledgementState === ACKNOWLEDGED,
    linkedPurchaseId: raw.linkedPurchaseToken ?? null,
    eventTime: null,
    raw: { ...raw, linkedPurchaseToken: undefined } as Record<string, unknown>,
  };
}

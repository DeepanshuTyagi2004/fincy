import type { JWSRenewalInfoDecodedPayload, JWSTransactionDecodedPayload } from '@apple/app-store-server-library';
import { mapAppleStatus } from './states.js';
import { StoreError, type StoreSnapshot } from './store.js';

const appleTime = (tx: JWSTransactionDecodedPayload): Date | null => {
  const ms = tx.purchaseDate ?? tx.signedDate;
  return ms === undefined ? null : new Date(ms);
};

/**
 * Maps a verified Apple transaction (+ renewal info + subscription `Status`)
 * to our snapshot. Fails closed on a malformed transaction.
 */
export function mapAppleSubscription(
  tx: JWSTransactionDecodedPayload,
  renewal: JWSRenewalInfoDecodedPayload | undefined,
  status: number | undefined,
): StoreSnapshot & { originalTransactionId: string } {
  if (tx.originalTransactionId === undefined || tx.productId === undefined) throw new StoreError('invalid');
  const revoked = tx.revocationDate !== undefined;
  const state = revoked ? 'revoked' : mapAppleStatus(status, renewal?.autoRenewStatus !== 0);
  const graceEnd = renewal?.gracePeriodExpiresDate;
  const expiresMs = state === 'grace' && graceEnd !== undefined ? graceEnd : tx.expiresDate;
  return {
    originalTransactionId: tx.originalTransactionId,
    productId: tx.productId,
    state,
    expiresAt: expiresMs === undefined ? null : new Date(expiresMs),
    accountLink: tx.appAccountToken?.toLowerCase() ?? null,
    environment: String(tx.environment).toLowerCase() === 'sandbox' ? 'sandbox' : 'production',
    acknowledged: true,
    linkedPurchaseId: null,
    eventTime: appleTime(tx),
    raw: { transaction: tx, renewal, status } as unknown as Record<string, unknown>,
  };
}

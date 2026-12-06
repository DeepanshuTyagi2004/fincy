import type { EntitlementState, StoreEnvironment } from './states.js';

/** What the store told us about one purchase, already mapped to our states. */
export interface StoreSnapshot {
  productId: string;
  state: EntitlementState;
  /** Access end: expiry, or the grace-period end while in grace. */
  expiresAt: Date | null;
  /** Account link set by the app at purchase time (our user id). */
  accountLink: string | null;
  environment: StoreEnvironment;
  acknowledged: boolean;
  /** Google `linkedPurchaseToken` (the purchase this one replaces). */
  linkedPurchaseId: string | null;
  /**
   * When the store says this access was bought or renewed (Apple `purchaseDate`, else `signedDate`).
   * Google gives none (null): a Google revocation can only be undone by a newer notification.
   */
  eventTime: Date | null;
  /** Kept in `raw_last_verified`; never logged. */
  raw: Record<string, unknown>;
}

/** `invalid`: the store does not know or reject it. `unavailable`: try again later. */
export class StoreError extends Error {
  constructor(readonly kind: 'invalid' | 'unavailable') {
    super(kind);
  }
}

export interface PlayVerifier {
  /** `purchases.subscriptionsv2.get` for a purchase token. */
  getSubscription(purchaseToken: string): Promise<StoreSnapshot>;
  /** `purchases.subscriptions.acknowledge`. */
  acknowledge(productId: string, purchaseToken: string): Promise<void>;
  /** `purchases.subscriptionsv2.cancel` (user-requested stop of renewals): access runs to the end of the paid period. */
  cancelSubscription(purchaseToken: string): Promise<void>;
}

export interface AppleNotification {
  uuid: string;
  type: string;
  originalTransactionId: string | null;
  /** Apple `signedDate`: when Apple produced the notification. */
  eventTime: Date | null;
}

export interface AppleVerifier {
  /** Verifies the JWS chain and bundle id, then confirms with the App Store Server API. */
  verifyTransaction(signedTransactionInfo: string): Promise<StoreSnapshot & { originalTransactionId: string }>;
  /** Current state from the App Store Server API. */
  getSnapshot(originalTransactionId: string): Promise<StoreSnapshot>;
  /** Verifies a V2 notification JWS (chain, bundle id) and decodes it. */
  verifyNotification(signedPayload: string): Promise<AppleNotification>;
}

/** Verifies the Pub/Sub push bearer token (signature, expiry, audience). Returns its claims. */
export type OidcVerifier = (bearer: string, audience: string) => Promise<{ email: string | null; emailVerified: boolean }>;

export interface StoreVerifiers {
  play: PlayVerifier;
  apple: AppleVerifier;
  oidc: OidcVerifier;
}

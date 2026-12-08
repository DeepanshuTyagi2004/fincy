/** Entitlement states (docs/SECURITY.md section 4.2). */
export const ENTITLEMENT_STATES = [
  'pending',
  'active',
  'grace',
  'on_hold',
  'paused',
  'canceled',
  'expired',
  'revoked',
] as const;
export type EntitlementState = (typeof ENTITLEMENT_STATES)[number];

export const PLATFORMS = ['google', 'apple'] as const;
export type StorePlatform = (typeof PLATFORMS)[number];

/** `comp`: a complimentary grant made by support from the CLI (DECISIONS #113). */
export const ENTITLEMENT_SOURCES = ['store', 'referral', 'comp'] as const;
export type EntitlementSource = (typeof ENTITLEMENT_SOURCES)[number];

export const ENVIRONMENTS = ['production', 'sandbox'] as const;
export type StoreEnvironment = (typeof ENVIRONMENTS)[number];

export const EVENT_ACTORS = ['verify', 'notification', 'reconcile', 'support', 'referral'] as const;
export type EventActor = (typeof EVENT_ACTORS)[number];

const ACCESS_STATES: readonly EntitlementState[] = ['active', 'grace', 'canceled'];

/** Access only in active, grace and canceled, and only until `validUntil`. */
export function grantsAccess(state: EntitlementState, validUntil: Date | null | undefined, at: Date): boolean {
  return ACCESS_STATES.includes(state) && validUntil instanceof Date && validUntil.getTime() > at.getTime();
}

export const ACCESS_STATE_LIST = ACCESS_STATES;

const GOOGLE_STATES: Record<string, EntitlementState> = {
  SUBSCRIPTION_STATE_ACTIVE: 'active',
  SUBSCRIPTION_STATE_IN_GRACE_PERIOD: 'grace',
  SUBSCRIPTION_STATE_ON_HOLD: 'on_hold',
  SUBSCRIPTION_STATE_PAUSED: 'paused',
  SUBSCRIPTION_STATE_CANCELED: 'canceled',
  SUBSCRIPTION_STATE_EXPIRED: 'expired',
  SUBSCRIPTION_STATE_PENDING: 'pending',
  SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED: 'expired',
};

/** Unknown value: no access, and an alert line (platform only, no payload). */
export function mapGoogleState(value: string | null | undefined): EntitlementState {
  const mapped = value === null || value === undefined ? undefined : GOOGLE_STATES[value];
  if (mapped === undefined) {
    console.warn('unknown_store_state', { platform: 'google' });
    return 'expired';
  }
  return mapped;
}

/** Apple `Status`: 1 active, 2 expired, 3 billing retry, 4 grace, 5 revoked. */
export function mapAppleStatus(status: number | undefined, autoRenews: boolean): EntitlementState {
  switch (status) {
    case 1:
      return autoRenews ? 'active' : 'canceled';
    case 2:
      return 'expired';
    case 3:
      return 'on_hold';
    case 4:
      return 'grace';
    case 5:
      return 'revoked';
    default:
      console.warn('unknown_store_state', { platform: 'apple' });
      return 'expired';
  }
}

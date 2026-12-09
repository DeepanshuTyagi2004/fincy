import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';
import { ENTITLEMENT_SOURCES, ENTITLEMENT_STATES, ENVIRONMENTS, EVENT_ACTORS, PLATFORMS } from './states.js';

/** One store subscription. Unique on (platform, store_purchase_id); never key on Google orderId. */
export const StorePurchaseSchema = defineEntity({
  name: 'StorePurchase',
  tableName: 'store_purchases',
  extends: BaseSchema,
  indexes: [{ properties: ['user'] }, { properties: ['linkedPurchase'] }],
  uniques: [{ properties: ['platform', 'storePurchaseId'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    platform: p.enum(PLATFORMS),
    storePurchaseId: p.string().length(4096),
    productId: p.string(),
    accountLink: p.string().nullable(),
    state: p.enum(ENTITLEMENT_STATES),
    expiresAt: p.datetime().nullable(),
    acknowledgedAt: p.datetime().nullable(),
    /** When access was revoked (refund, chargeback); a notification older than this cannot reinstate it. */
    revokedAt: p.datetime().nullable(),
    linkedPurchase: () => p.manyToOne(StorePurchaseSchema).deleteRule('set null').updateRule('cascade').nullable(),
    environment: p.enum(ENVIRONMENTS),
    rawLastVerified: p.json<Record<string, unknown>>().nullable(),
  },
});

/** One row per user, entitlement and source. The only table feature checks read. */
export const EntitlementSchema = defineEntity({
  name: 'Entitlement',
  tableName: 'entitlements',
  extends: BaseSchema,
  indexes: [{ properties: ['sourcePurchase'] }],
  uniques: [{ properties: ['user', 'entitlement', 'source'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    entitlement: p.string(),
    source: p.enum(ENTITLEMENT_SOURCES),
    sourcePurchase: () => p.manyToOne(StorePurchaseSchema).deleteRule('set null').updateRule('cascade').nullable(),
    state: p.enum(ENTITLEMENT_STATES),
    validUntil: p.datetime().nullable(),
  },
});

/** Raw store notifications, deduplicated on `message_id`. */
export const StoreNotificationSchema = defineEntity({
  name: 'StoreNotification',
  tableName: 'store_notifications',
  extends: BaseSchema,
  properties: {
    platform: p.enum(PLATFORMS),
    messageId: p.string().unique(),
    receivedAt: p.datetime(),
    /** Raw payload, nulled by the reconcile job after 30 days. */
    signedPayload: p.text().nullable(),
    notificationType: p.string().nullable(),
    purchaseId: p.uuid().nullable(),
    processedAt: p.datetime().nullable(),
    outcome: p.string().nullable(),
  },
});

/** Append-only audit trail (a trigger rejects UPDATE and DELETE). No FK: it outlives account deletion. */
export const EntitlementEventSchema = defineEntity({
  name: 'EntitlementEvent',
  tableName: 'entitlement_events',
  extends: BaseSchema,
  triggers: [
    {
      name: 'append_only',
      timing: 'before',
      events: ['update', 'delete'],
      body: "raise exception 'entitlement_events is append-only';",
    },
  ],
  properties: {
    userId: p.uuid(),
    purchaseId: p.uuid().nullable(),
    fromState: p.string(),
    toState: p.string(),
    reason: p.string(),
    actor: p.enum(EVENT_ACTORS),
    at: p.datetime().onCreate(() => new Date()),
  },
});

/**
 * Complimentary Premium granted by support from the CLI (DECISIONS #113), never by the app.
 * `ends_at` null means open-ended. Revoking sets `revoked_at`; the row stays while the account
 * lives. Feature checks read `entitlements` (source `comp`), not this table.
 */
export const CompGrantSchema = defineEntity({
  name: 'CompGrant',
  tableName: 'comp_grants',
  extends: BaseSchema,
  indexes: [{ properties: ['user'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    grantedBy: p.string(),
    reason: p.string().length(500),
    startsAt: p.datetime(),
    endsAt: p.datetime().nullable(),
    revokedAt: p.datetime().nullable(),
  },
});

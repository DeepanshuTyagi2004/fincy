import type { EntityManager } from '@mikro-orm/postgresql';
import type { EntitlementPort } from '../ports.js';
import { EntitlementEventSchema, EntitlementSchema, StorePurchaseSchema } from './billing.entity.js';
import { REFERRAL_DAYS } from './products.js';
import {
  ACCESS_STATE_LIST,
  grantsAccess,
  type EntitlementSource,
  type EntitlementState,
  type EventActor,
} from './states.js';

export const PREMIUM = 'premium';
const DAY_MS = 86_400_000;

/** Milliseconds of an optional date; no date sorts first. */
const ms = (d: Date | null | undefined): number => (d instanceof Date ? d.getTime() : 0);

/** What `GET /entitlements` and the purchase endpoints return. */
export interface EntitlementsView {
  premium: boolean;
  source: EntitlementSource | null;
  expiresAt: string | null;
  state: EntitlementState | 'none';
}

/** Serialises writes per user (released at the end of the transaction). Call inside `em.transactional`. */
export async function lockUser(em: EntityManager, userId: string): Promise<void> {
  await em.execute('select pg_advisory_xact_lock(hashtextextended(?, 0))', [`user:${userId}`]);
}

function writeEvent(
  em: EntityManager,
  e: { userId: string; purchaseId: string | null; from: string; to: string; reason: string; actor: EventActor },
): void {
  em.create(EntitlementEventSchema, {
    userId: e.userId,
    purchaseId: e.purchaseId,
    fromState: e.from,
    toState: e.to,
    reason: e.reason,
    actor: e.actor,
  } as never);
}

/** When the store access ends, in ms; `now` when the row gives none. */
const storeAccessEnd = (row: { state: EntitlementState; validUntil?: Date | null | undefined } | null, now: Date): number =>
  row !== null && grantsAccess(row.state, row.validUntil, now) ? ms(row.validUntil) : now.getTime();

/**
 * A free referral month is not spent while a paid plan runs (DECISIONS #72): its unused time starts where the
 * store access ends. When that end moves from `before` to `after` (a purchase, a renewal, a refund), the unused
 * time moves with it. A month already over stays over.
 */
async function moveReferral(em: EntityManager, userId: string, before: number, after: number, now: Date): Promise<void> {
  if (before === after) return;
  const row = await em.findOne(EntitlementSchema, { user: userId, entitlement: PREMIUM, source: 'referral' }, { refresh: true });
  if (row === null || !grantsAccess(row.state, row.validUntil, now)) return;
  const unused = ms(row.validUntil) - before;
  if (unused > 0) row.validUntil = new Date(after + unused);
}

/** For a user whose last purchase moved away (only ever after its period ended): the `store` row gives nothing. */
async function dropStoreEntitlement(em: EntityManager, userId: string, actor: EventActor, reason: string): Promise<void> {
  // A live account that held a purchase always has this row.
  const row = await em.findOneOrFail(EntitlementSchema, { user: userId, entitlement: PREMIUM, source: 'store' });
  const from = row.state;
  if (ACCESS_STATE_LIST.includes(from)) row.state = 'expired';
  const purchaseId = row.sourcePurchase!.id;
  row.sourcePurchase = null;
  writeEvent(em, { userId, purchaseId, from, to: row.state, reason, actor });
}

/**
 * Rebuilds the user's `store` entitlement from their purchases: the purchase
 * that grants access for longest wins, else the one that ends last. Writes an
 * `entitlement_events` row when the state changes, and always when the last
 * purchase has moved to another account. Call inside a transaction after
 * `lockUser`.
 */
export async function recomputeStoreEntitlement(
  em: EntityManager,
  userId: string,
  actor: EventActor,
  reason: string,
  now: Date,
): Promise<void> {
  const purchases = await em.find(StorePurchaseSchema, { user: userId });
  if (purchases.length === 0) return dropStoreEntitlement(em, userId, actor, reason);
  const granting = purchases.filter((p) => grantsAccess(p.state, p.expiresAt, now));
  const pool = granting.length > 0 ? granting : purchases;
  const best = pool.reduce((a, b) => (ms(b.expiresAt) > ms(a.expiresAt) ? b : a));
  const state: EntitlementState = granting.length > 0 || !ACCESS_STATE_LIST.includes(best.state) ? best.state : 'expired';

  const row = await em.findOne(EntitlementSchema, { user: userId, entitlement: PREMIUM, source: 'store' });
  const from = row?.state ?? 'none';
  const paidUntil = storeAccessEnd(row, now);
  await moveReferral(em, userId, paidUntil, storeAccessEnd({ state, validUntil: best.expiresAt ?? null }, now), now);
  if (row === null) {
    em.create(EntitlementSchema, {
      user: userId,
      entitlement: PREMIUM,
      source: 'store',
      sourcePurchase: best.id,
      state,
      validUntil: best.expiresAt,
    } as never);
  } else {
    row.sourcePurchase = em.getReference(StorePurchaseSchema, best.id) as never;
    row.state = state;
    row.validUntil = best.expiresAt;
  }
  if (from !== state) writeEvent(em, { userId, purchaseId: best.id, from, to: state, reason, actor });
}

/**
 * Marks lapsed access rows (active/grace/canceled past `valid_until`) as expired,
 * with an event each. Per user, under the same advisory lock as purchases and
 * webhooks, and re-read after the lock: a renewal committed meanwhile is never
 * overwritten.
 */
export async function expireLapsed(em: EntityManager, now: Date, actor: EventActor): Promise<number> {
  const candidates: { user_id: string }[] = await em.execute(
    `select distinct user_id from entitlements where state in (${ACCESS_STATE_LIST.map(() => '?').join(', ')}) and valid_until <= ?`,
    [...ACCESS_STATE_LIST, now],
  );
  let expired = 0;
  for (const { user_id: userId } of candidates) {
    await lockUser(em, userId);
    const rows = await em.find(
      EntitlementSchema,
      { user: userId, state: { $in: [...ACCESS_STATE_LIST] }, validUntil: { $lte: now } },
      { refresh: true },
    );
    for (const row of rows) {
      const from = row.state;
      row.state = 'expired';
      writeEvent(em, { userId, purchaseId: row.sourcePurchase?.id ?? null, from, to: 'expired', reason: 'lapsed', actor });
    }
    expired += rows.length;
  }
  return expired;
}

/**
 * The user's current entitlement: the access row that lasts longest, else the latest row. A referral month
 * waiting behind a paid plan is left out, so the plan is what shows.
 */
export async function entitlementsView(em: EntityManager, userId: string, now: Date): Promise<EntitlementsView> {
  const rows = await em.find(EntitlementSchema, { user: userId, entitlement: PREMIUM });
  if (rows.length === 0) return { premium: false, source: null, expiresAt: null, state: 'none' };
  const granting = rows.filter((r) => grantsAccess(r.state, r.validUntil, now));
  const paying = granting.some((r) => r.source === 'store');
  const pool = paying ? granting.filter((r) => r.source !== 'referral') : granting.length > 0 ? granting : rows;
  const best = pool.reduce((a, b) => (ms(b.validUntil) > ms(a.validUntil) ? b : a));
  return {
    premium: granting.length > 0,
    source: best.source,
    expiresAt: best.validUntil instanceof Date ? best.validUntil.toISOString() : null,
    state: best.state,
  };
}

/** `EntitlementPort` over the `entitlements` table. `now` is injectable for tests. */
export function createBillingEntitlements(now: () => Date = () => new Date()): EntitlementPort {
  return {
    async isPremium(em, userId, at) {
      const count = await em.count(EntitlementSchema, {
        user: userId,
        entitlement: PREMIUM,
        state: { $in: [...ACCESS_STATE_LIST] },
        validUntil: { $gt: at },
      });
      return count > 0;
    },
    async grantReferral(em, userId, days = REFERRAL_DAYS) {
      await em.transactional(async (tem) => {
        await lockUser(tem, userId);
        const at = now();
        const row = await tem.findOne(EntitlementSchema, { user: userId, entitlement: PREMIUM, source: 'referral' });
        const running = row !== null && grantsAccess(row.state, row.validUntil, at);
        const store = await tem.findOne(EntitlementSchema, { user: userId, entitlement: PREMIUM, source: 'store' });
        // After the month already earned, and after the paid plan.
        const base = Math.max(storeAccessEnd(store, at), running ? (row.validUntil as Date).getTime() : 0);
        const validUntil = new Date(base + days * DAY_MS);
        const from = row?.state ?? 'none';
        if (row === null) {
          tem.create(EntitlementSchema, {
            user: userId,
            entitlement: PREMIUM,
            source: 'referral',
            state: 'active',
            validUntil,
          } as never);
        } else {
          row.state = 'active';
          row.validUntil = validUntil;
        }
        writeEvent(tem, { userId, purchaseId: null, from, to: 'active', reason: 'referral_grant', actor: 'referral' });
      });
    },
  };
}

export const billingEntitlements: EntitlementPort = createBillingEntitlements();

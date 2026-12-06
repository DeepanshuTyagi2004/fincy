import type { InferEntity } from '@mikro-orm/core';
import type { EntityManager } from '@mikro-orm/postgresql';
import { z } from 'zod';
import type { Config } from '../../config.js';
import { HttpError } from '../../http/errors.js';
import { StoreNotificationSchema, StorePurchaseSchema } from './billing.entity.js';
import { entitlementsView, expireLapsed, lockUser, recomputeStoreEntitlement, type EntitlementsView } from './entitlements.js';
import { isKnownProduct } from './products.js';
import { grantsAccess, type EventActor, type StorePlatform } from './states.js';
import { StoreError, type StoreSnapshot, type StoreVerifiers } from './store.js';

export interface BillingServiceDeps {
  config: Pick<Config, 'GOOGLE_PLAY_PACKAGE_NAME' | 'STORE_ALLOW_SANDBOX'>;
  verifiers: Pick<StoreVerifiers, 'play' | 'apple'>;
  now: () => Date;
}

export interface ReconcileResult {
  checked: number;
  failed: number;
  acknowledged: number;
  expired: number;
}

const RTDN_DATA = z.looseObject({
  packageName: z.string().optional(),
  subscriptionNotification: z.looseObject({ purchaseToken: z.string().min(1) }).optional(),
  voidedPurchaseNotification: z
    .looseObject({ purchaseToken: z.string().min(1), productType: z.number().optional() })
    .optional(),
  testNotification: z.looseObject({}).optional(),
});

/** Google `voidedPurchaseNotification.productType` for subscriptions. */
const VOIDED_SUBSCRIPTION = 1;

export function createBillingService({ config, verifiers, now }: BillingServiceDeps) {
  const { play, apple } = verifiers;

  /** Store errors on a user request: unknown purchase is the caller's fault, an outage is ours. */
  async function fromStore<T>(call: () => Promise<T>): Promise<T> {
    try {
      return await call();
    } catch (err) {
      if (!(err instanceof StoreError)) throw err;
      throw err.kind === 'invalid' ? new HttpError(400, 'invalid_purchase') : new HttpError(503, 'store_unavailable');
    }
  }

  /** One transaction per purchase at a time, so parallel posts and webhooks never interleave. */
  async function lockPurchase(em: EntityManager, platform: StorePlatform, storeId: string): Promise<void> {
    await em.execute('select pg_advisory_xact_lock(hashtextextended(?, 0))', [`purchase:${platform}:${storeId}`]);
  }

  /** Writes what the store said onto the purchase row and rebuilds the owner's entitlement. */
  async function applySnapshot(
    em: EntityManager,
    purchase: InferEntity<typeof StorePurchaseSchema>,
    snap: StoreSnapshot,
    actor: EventActor,
    reason: string,
  ): Promise<void> {
    purchase.productId = snap.productId;
    purchase.state = snap.state;
    purchase.expiresAt = snap.expiresAt;
    purchase.environment = snap.environment;
    purchase.rawLastVerified = snap.raw;
    purchase.accountLink ??= snap.accountLink;
    if (snap.acknowledged) purchase.acknowledgedAt ??= now();
    await lockUser(em, purchase.user.id);
    await recomputeStoreEntitlement(em, purchase.user.id, actor, reason, now());
  }

  /** Verified purchase for `userId`. Idempotent: the same store id always maps to one row. */
  async function record(
    em: EntityManager,
    userId: string,
    platform: StorePlatform,
    storeId: string,
    snap: StoreSnapshot,
  ): Promise<void> {
    if (!isKnownProduct(snap.productId)) throw new HttpError(400, 'unknown_product');
    if (snap.environment === 'sandbox' && !config.STORE_ALLOW_SANDBOX) throw new HttpError(400, 'invalid_purchase');
    if (snap.state === 'pending') throw new HttpError(409, 'purchase_pending');
    // The app sets our user id as the account link when it starts the purchase.
    if (snap.accountLink === null) throw new HttpError(400, 'account_link_missing');
    if (snap.accountLink.toLowerCase() !== userId) throw new HttpError(409, 'purchase_owned');

    await em.transactional(async (tem) => {
      await lockPurchase(tem, platform, storeId);
      let purchase = await tem.findOne(StorePurchaseSchema, { platform, storePurchaseId: storeId });
      if (purchase !== null && purchase.user.id !== userId) throw new HttpError(409, 'purchase_owned');
      purchase ??= tem.create(StorePurchaseSchema, {
        user: userId,
        platform,
        storePurchaseId: storeId,
        productId: snap.productId,
        state: snap.state,
        environment: snap.environment,
      } as never);

      if (snap.linkedPurchaseId !== null) {
        const old = await tem.findOne(StorePurchaseSchema, { platform, storePurchaseId: snap.linkedPurchaseId });
        if (old !== null) {
          purchase.linkedPurchase = old as never;
          if (old.state !== 'revoked') {
            old.state = 'revoked';
            await lockUser(tem, old.user.id);
            await recomputeStoreEntitlement(tem, old.user.id, 'verify', 'purchase_linked', now());
          }
        }
      }
      await applySnapshot(tem, purchase, snap, 'verify', 'purchase_verified');
    });
  }

  /** Acknowledges a granted Google purchase. A failure is retried by the reconcile job. */
  async function acknowledgeGoogle(em: EntityManager, token: string): Promise<boolean> {
    const purchase = await em.findOneOrFail(StorePurchaseSchema, { platform: 'google', storePurchaseId: token });
    if (purchase.acknowledgedAt || !grantsAccess(purchase.state, purchase.expiresAt, now())) return false;
    try {
      await play.acknowledge(purchase.productId, token);
    } catch {
      console.warn('acknowledge_failed', { platform: 'google' });
      return false;
    }
    purchase.acknowledgedAt = now();
    await em.flush();
    return true;
  }

  async function verifyGoogle(
    em: EntityManager,
    userId: string,
    body: { productId: string; purchaseToken: string },
  ): Promise<EntitlementsView> {
    if (!isKnownProduct(body.productId)) throw new HttpError(400, 'unknown_product');
    const snap = await fromStore(() => play.getSubscription(body.purchaseToken));
    if (snap.productId !== body.productId) throw new HttpError(400, 'invalid_purchase');
    await record(em, userId, 'google', body.purchaseToken, snap);
    if (!snap.acknowledged) await acknowledgeGoogle(em, body.purchaseToken);
    return entitlementsView(em, userId, now());
  }

  async function verifyApple(
    em: EntityManager,
    userId: string,
    body: { signedTransactionInfo: string },
  ): Promise<EntitlementsView> {
    const snap = await fromStore(() => apple.verifyTransaction(body.signedTransactionInfo));
    await record(em, userId, 'apple', snap.originalTransactionId, snap);
    return entitlementsView(em, userId, now());
  }

  /**
   * Dedupes on `message_id`, runs `process`, then marks the row processed. A
   * redelivery of a processed message is a no-op; an unprocessed one (the first
   * try failed) runs again. `process` must throw to make the store retry.
   */
  async function notification(
    em: EntityManager,
    platform: StorePlatform,
    messageId: string,
    signedPayload: string,
    process: () => Promise<string>,
  ): Promise<void> {
    const inserted = await em.execute(
        `insert into store_notifications (id, created_at, updated_at, platform, message_id, received_at, signed_payload)
         values (gen_random_uuid(), now(), now(), ?, ?, now(), ?) on conflict (message_id) do nothing returning id`,
        [platform, messageId, signedPayload],
      );
    const row = await em.findOneOrFail(StoreNotificationSchema, { messageId });
    if (inserted.length === 0 && row.processedAt) return;
    const outcome = await process();
    row.outcome = outcome;
    row.processedAt = now();
    await em.flush();
  }

  /** Re-reads the store and applies it. Never trusts the notification's own content. */
  async function resync(
    em: EntityManager,
    platform: StorePlatform,
    storeId: string,
    read: () => Promise<StoreSnapshot>,
    actor: EventActor,
  ): Promise<string> {
    if ((await em.count(StorePurchaseSchema, { platform, storePurchaseId: storeId })) === 0) return 'unknown_purchase';
    let snap: StoreSnapshot;
    try {
      snap = await read();
    } catch (err) {
      // Unreachable store: fail so it retries. A rejected id changes nothing.
      if (err instanceof StoreError && err.kind === 'invalid') return 'store_rejected';
      throw new HttpError(503, 'store_unavailable');
    }
    await em.transactional(async (tem) => {
      await lockPurchase(tem, platform, storeId);
      const purchase = await tem.findOneOrFail(StorePurchaseSchema, { platform, storePurchaseId: storeId });
      await applySnapshot(tem, purchase, snap, actor, 'store_update');
    });
    return 'applied';
  }

  async function googleRtdn(
    em: EntityManager,
    envelope: { message: { messageId: string; data: string } },
  ): Promise<void> {
    const { messageId, data } = envelope.message;
    await notification(em, 'google', messageId, data, async () => {
      let parsed;
      try {
        parsed = RTDN_DATA.parse(JSON.parse(Buffer.from(data, 'base64').toString('utf8')));
      } catch {
        return 'malformed';
      }
      const pkg = config.GOOGLE_PLAY_PACKAGE_NAME;
      if (pkg === undefined || parsed.packageName !== pkg) return 'ignored';
      if (parsed.testNotification !== undefined) return 'test';
      const sub = parsed.subscriptionNotification;
      if (sub !== undefined) {
        return resync(em, 'google', sub.purchaseToken, () => play.getSubscription(sub.purchaseToken), 'notification');
      }
      const voided = parsed.voidedPurchaseNotification;
      if (voided?.productType === VOIDED_SUBSCRIPTION) return revoke(em, 'google', voided.purchaseToken);
      return 'ignored';
    });
  }

  /** Refund or chargeback: access ends at once. */
  async function revoke(em: EntityManager, platform: StorePlatform, storeId: string): Promise<string> {
    return em.transactional(async (tem) => {
      await lockPurchase(tem, platform, storeId);
      const purchase = await tem.findOne(StorePurchaseSchema, { platform, storePurchaseId: storeId });
      if (purchase === null) return 'unknown_purchase';
      purchase.state = 'revoked';
      await lockUser(tem, purchase.user.id);
      await recomputeStoreEntitlement(tem, purchase.user.id, 'notification', 'voided', now());
      return 'revoked';
    });
  }

  async function appleNotification(em: EntityManager, signedPayload: string): Promise<void> {
    let note;
    try {
      note = await apple.verifyNotification(signedPayload);
    } catch (err) {
      if (err instanceof StoreError && err.kind === 'invalid') throw new HttpError(400, 'invalid_notification');
      throw new HttpError(503, 'store_unavailable');
    }
    await notification(em, 'apple', note.uuid, signedPayload, async () => {
      const id = note.originalTransactionId;
      if (note.type === 'TEST') return 'test';
      if (id === null || note.type === 'CONSUMPTION_REQUEST') return 'ignored';
      return resync(em, 'apple', id, () => apple.getSnapshot(id), 'notification');
    });
  }

  /** Daily job: re-verify live purchases, retry acknowledgements, expire lapsed rows. */
  async function reconcile(em: EntityManager): Promise<ReconcileResult> {
    const result: ReconcileResult = { checked: 0, failed: 0, acknowledged: 0, expired: 0 };
    const live = await em.find(StorePurchaseSchema, { state: { $nin: ['expired', 'revoked'] } });
    for (const { platform, storePurchaseId } of live) {
      result.checked++;
      const read = () => (platform === 'google' ? play.getSubscription(storePurchaseId) : apple.getSnapshot(storePurchaseId));
      try {
        const snap = await read();
        await em.transactional(async (tem) => {
          await lockPurchase(tem, platform, storePurchaseId);
          const purchase = await tem.findOneOrFail(StorePurchaseSchema, { platform, storePurchaseId });
          await applySnapshot(tem, purchase, snap, 'reconcile', 'reconcile');
        });
      } catch {
        result.failed++;
      }
    }
    const unacknowledged = await em.find(StorePurchaseSchema, { platform: 'google', acknowledgedAt: null });
    for (const purchase of unacknowledged) {
      if (await acknowledgeGoogle(em, purchase.storePurchaseId)) result.acknowledged++;
    }
    await em.transactional(async (tem) => {
      result.expired = await expireLapsed(tem, now(), 'reconcile');
    });
    return result;
  }

  return {
    verifyGoogle,
    verifyApple,
    googleRtdn,
    appleNotification,
    reconcile,
    view: (em: EntityManager, userId: string) => entitlementsView(em, userId, now()),
  };
}

export type BillingService = ReturnType<typeof createBillingService>;

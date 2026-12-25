import type { FilterQuery, InferEntity } from '@mikro-orm/core';
import type { EntityManager } from '@mikro-orm/postgresql';
import { z } from 'zod';
import type { Config } from '../../config.js';
import { HttpError } from '../../http/errors.js';
import { UserSchema } from '../users/user.entity.js';
import { StoreNotificationSchema, StorePurchaseSchema } from './billing.entity.js';
import { entitlementsView, expireLapsed, lockUser, recomputeStoreEntitlement, type EntitlementsView } from './entitlements.js';
import { isKnownProduct } from './products.js';
import { ACCESS_STATE_LIST, grantsAccess, type EventActor, type StorePlatform } from './states.js';
import { StoreError, type StoreSnapshot, type StoreVerifiers } from './store.js';

export interface BillingServiceDeps {
  config: Pick<Config, 'GOOGLE_PLAY_PACKAGE_NAME' | 'STORE_ALLOW_SANDBOX' | 'STORE_REVIEWER_USER_IDS'>;
  verifiers: Pick<StoreVerifiers, 'play' | 'apple'>;
  /** Defaults to the system clock. */
  now?: () => Date;
}

export interface ReconcileResult {
  checked: number;
  failed: number;
  acknowledged: number;
  expired: number;
  /** Notification payloads past retention that were erased. */
  purged: number;
}

/** Raw notification payloads are kept this long, then erased (id, type, times and purchase link stay). */
export const NOTIFICATION_RETENTION_DAYS = 30;

interface NotificationResult {
  outcome: string;
  type: string;
  purchaseId: string | null;
}

const RTDN_DATA = z.looseObject({
  packageName: z.string().optional(),
  eventTimeMillis: z.string().regex(/^\d{1,16}$/).optional(),
  subscriptionNotification: z.looseObject({ purchaseToken: z.string().min(1) }).optional(),
  voidedPurchaseNotification: z
    .looseObject({ purchaseToken: z.string().min(1), productType: z.number().optional() })
    .optional(),
  testNotification: z.looseObject({}).optional(),
});

/** Google `voidedPurchaseNotification.productType` for subscriptions. */
const VOIDED_SUBSCRIPTION = 1;

export function createBillingService({ config, verifiers, now = () => new Date() }: BillingServiceDeps) {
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

  /**
   * Whether the account is deleted. Reads the user row `for share`, so a deletion (an update of that row)
   * cannot start or finish until this transaction ends: what is written after the check is erased by it,
   * never written after it. Call it before writing any row the deletion also writes, or the two deadlock.
   */
  async function isDeleted(em: EntityManager, userId: string): Promise<boolean> {
    const [row] = await em.execute<{ deleted_at: Date | null }[]>('select deleted_at from users where id = ? for share', [userId]);
    return row !== undefined && row.deleted_at !== null;
  }

  /** Sandbox and test purchases count only where allowed: everywhere outside production, else for store reviewers. */
  const mayUse = (userId: string, snap: StoreSnapshot): boolean =>
    snap.environment !== 'sandbox' || config.STORE_ALLOW_SANDBOX || config.STORE_REVIEWER_USER_IDS.includes(userId);

  /**
   * The App Store keeps one subscription id per Apple ID, so a second Fincy account on that Apple ID can buy
   * it again under its own token. The owner's own renewals keep the token the row was accepted with.
   */
  const boughtByAnother = (purchase: PurchaseRow, snap: StoreSnapshot): boolean => {
    if (purchase.platform !== 'apple' || snap.accountLink === null) return false;
    const link = snap.accountLink.toLowerCase();
    return link !== purchase.user.id && link !== purchase.accountLink?.toLowerCase();
  };

  /**
   * Store answers that must not reach the owner's row: what another account bought (a refund still ends
   * access), and sandbox access the owner may not have.
   */
  const refused = (purchase: PurchaseRow, snap: StoreSnapshot): boolean =>
    boughtByAnother(purchase, snap)
      ? snap.state !== 'revoked'
      : grantsAccess(snap.state, snap.expiresAt, now()) && !mayUse(purchase.user.id, snap);

  /**
   * Whether `userId` may take over a subscription another account holds (DECISIONS #207). `link` is the token
   * the store has on it now. A deleted account's goes to whoever presents it, unless it names another live
   * account. A live account keeps it while its period runs, and after that only a purchase made from the new
   * account takes it.
   */
  async function mayMove(em: EntityManager, purchase: PurchaseRow, userId: string, link: string): Promise<boolean> {
    if (purchase.platform !== 'apple') return false;
    if (await isDeleted(em, purchase.user.id)) {
      return link === userId || (z.guid().safeParse(link).success && (await isDeleted(em, link)));
    }
    return link === userId && !grantsAccess(purchase.state, purchase.expiresAt, now());
  }

  /** Hands the row to `userId` and takes the old owner's store entitlement away in the same transaction. */
  async function move(em: EntityManager, purchase: PurchaseRow, userId: string): Promise<void> {
    const from = purchase.user.id;
    // Both users, in id order, so two moves crossing each other cannot deadlock.
    for (const id of [from, userId].sort()) await lockUser(em, id);
    purchase.user = em.getReference(UserSchema, userId) as never;
    await em.flush();
    if (!(await isDeleted(em, from))) await recomputeStoreEntitlement(em, from, 'verify', 'purchase_moved', now());
  }

  /**
   * Writes what the store said onto the purchase row and rebuilds the owner's entitlement.
   * False when the answer is refused: the row is left as it was, so its access runs out by itself.
   */
  async function applySnapshot(
    em: EntityManager,
    purchase: InferEntity<typeof StorePurchaseSchema>,
    snap: StoreSnapshot,
    actor: EventActor,
    reason: string,
  ): Promise<boolean> {
    if (refused(purchase, snap)) return false;
    purchase.productId = snap.productId;
    purchase.state = snap.state;
    purchase.expiresAt = snap.expiresAt;
    purchase.environment = snap.environment;
    purchase.revokedAt = snap.state === 'revoked' ? (purchase.revokedAt ?? now()) : null;
    // A deleted account stays erased: only the store state is tracked (refund/webhook mapping). No raw
    // payload, no account link, no entitlement rows or events are written for it.
    if (await isDeleted(em, purchase.user.id)) return true;
    purchase.rawLastVerified = snap.raw;
    purchase.accountLink ??= snap.accountLink;
    if (snap.acknowledged) purchase.acknowledgedAt ??= now();
    await lockUser(em, purchase.user.id);
    await recomputeStoreEntitlement(em, purchase.user.id, actor, reason, now());
    return true;
  }

  /**
   * A revoked purchase comes back only when the store shows access again AND the purchase/renewal
   * time is newer than the revocation. Apple snapshots carry that time; Google ones do not, so a
   * Google revocation is only undone by a newer notification (see `resync`).
   */
  const reinstates = (purchase: { revokedAt?: Date | null | undefined }, snap: StoreSnapshot): boolean =>
    ACCESS_STATE_LIST.includes(snap.state) && snap.eventTime !== null && snap.eventTime > (purchase.revokedAt as Date);

  /** SECURITY section 4: a purchase tied to another account is refused and logged (possible sharing or fraud). Code word only: no ids. */
  const ownedElsewhere = (): HttpError => {
    console.warn('purchase_owned');
    return new HttpError(409, 'purchase_owned');
  };

  /** Verified purchase for `userId`. Idempotent: the same store id always maps to one row. */
  async function record(
    em: EntityManager,
    userId: string,
    platform: StorePlatform,
    storeId: string,
    snap: StoreSnapshot,
  ): Promise<void> {
    if (!isKnownProduct(snap.productId)) throw new HttpError(400, 'unknown_product');
    if (!mayUse(userId, snap)) throw new HttpError(400, 'invalid_purchase');
    if (snap.state === 'pending') throw new HttpError(409, 'purchase_pending');
    // The app sets our user id as the account link when it starts the purchase.
    const link = snap.accountLink?.toLowerCase() ?? null;

    await em.transactional(async (tem) => {
      await lockPurchase(tem, platform, storeId);
      // A deleted account takes nothing: nothing is written, and with no acknowledgement Google refunds it.
      // Asked first, so the account is held before any of its rows is written (see `isDeleted`).
      if (await isDeleted(tem, userId)) throw new HttpError(401, 'unauthorized');
      let purchase = await tem.findOne(StorePurchaseSchema, { platform, storePurchaseId: storeId }, { refresh: true });
      // Play drops the link of a plan bought again in the Play Store once it is acknowledged: the row then says whose it is.
      if (link === null && purchase === null) throw new HttpError(400, 'account_link_missing');
      const moving = purchase !== null && purchase.user.id !== userId;
      const allowed = moving
        ? link !== null && (await mayMove(tem, purchase!, userId, link))
        : link === null || link === userId || link === purchase?.accountLink?.toLowerCase();
      if (!allowed) throw ownedElsewhere();
      const wasRevoked = purchase?.state === 'revoked';
      purchase ??= tem.create(StorePurchaseSchema, {
        user: userId,
        platform,
        storePurchaseId: storeId,
        productId: snap.productId,
        state: snap.state,
        environment: snap.environment,
      } as never);

      if (wasRevoked && !reinstates(purchase, snap)) return;
      if (moving) {
        await move(tem, purchase, userId);
        purchase.accountLink = snap.accountLink;
      }

      if (snap.linkedPurchaseId !== null) {
        const old = await tem.findOne(StorePurchaseSchema, { platform, storePurchaseId: snap.linkedPurchaseId });
        // Only the owner's own earlier purchase is replaced; another account's is never touched.
        if (old !== null && old.user.id === userId) {
          purchase.linkedPurchase = old as never;
          if (old.state !== 'revoked') {
            old.state = 'revoked';
            old.revokedAt = now();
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
    process: () => Promise<NotificationResult>,
  ): Promise<void> {
    const inserted = await em.execute(
      `insert into store_notifications (id, created_at, updated_at, platform, message_id, received_at, signed_payload)
       values (gen_random_uuid(), now(), now(), ?, ?, now(), ?) on conflict (message_id) do nothing returning id`,
      [platform, messageId, signedPayload],
    );
    const row = await em.findOneOrFail(StoreNotificationSchema, { messageId });
    if (inserted.length === 0 && row.processedAt) return;
    const result = await process();
    row.outcome = result.outcome;
    row.notificationType = result.type;
    row.purchaseId = result.purchaseId;
    row.processedAt = now();
    await em.flush();
  }

  /**
   * Re-reads the store and applies it. A revoked purchase stays revoked unless the
   * store says access is back AND the notification is newer than the revocation.
   */
  async function resync(
    em: EntityManager,
    platform: StorePlatform,
    storeId: string,
    read: () => Promise<StoreSnapshot>,
    actor: EventActor,
    type: string,
    eventTime: Date | null,
  ): Promise<NotificationResult> {
    const known = await em.findOne(StorePurchaseSchema, { platform, storePurchaseId: storeId });
    if (known === null) return { outcome: 'unknown_purchase', type, purchaseId: null };
    const done = (outcome: string): NotificationResult => ({ outcome, type, purchaseId: known.id });
    let snap: StoreSnapshot;
    try {
      snap = await read();
    } catch (err) {
      // Unreachable store: fail so it retries. A rejected id changes nothing.
      if (err instanceof StoreError && err.kind === 'invalid') return done('store_rejected');
      throw new HttpError(503, 'store_unavailable');
    }
    return em.transactional(async (tem) => {
      await lockPurchase(tem, platform, storeId);
      // Read again after the lock: the row may have moved to another account since `known` was read.
      const purchase = await tem.findOneOrFail(StorePurchaseSchema, { platform, storePurchaseId: storeId }, { refresh: true });
      if (purchase.state === 'revoked') {
        const back = ACCESS_STATE_LIST.includes(snap.state) && eventTime !== null && eventTime > (purchase.revokedAt as Date);
        if (!back) return done('revoked_sticky');
      }
      return done((await applySnapshot(tem, purchase, snap, actor, 'store_update')) ? 'applied' : 'refused');
    });
  }

  /**
   * A first purchase the app never posted (closed or offline before it could): grants it to the account
   * in Google's own account link, so Play does not refund it after 3 days. `record` applies the same
   * rules as the app's verify call; anything it refuses stays `unknown_purchase`.
   */
  async function firstGooglePurchase(em: EntityManager, token: string): Promise<NotificationResult> {
    const unknown: NotificationResult = { outcome: 'unknown_purchase', type: 'subscription', purchaseId: null };
    let snap: StoreSnapshot;
    try {
      snap = await play.getSubscription(token);
    } catch (err) {
      if (err instanceof StoreError && err.kind === 'invalid') return unknown;
      throw new HttpError(503, 'store_unavailable');
    }
    const userId = z.guid().safeParse(snap.accountLink?.toLowerCase()).data;
    if (userId === undefined || !grantsAccess(snap.state, snap.expiresAt, now())) return unknown;
    if ((await em.count(UserSchema, { id: userId, deletedAt: null })) === 0) return unknown;
    try {
      await record(em, userId, 'google', token, snap);
    } catch (err) {
      if (err instanceof HttpError) return unknown;
      throw err;
    }
    if (!snap.acknowledged) await acknowledgeGoogle(em, token);
    const purchase = await em.findOneOrFail(StorePurchaseSchema, { platform: 'google', storePurchaseId: token });
    return { outcome: 'granted', type: 'subscription', purchaseId: purchase.id };
  }

  async function googleRtdn(
    em: EntityManager,
    envelope: { message: { messageId: string; data: string } },
  ): Promise<void> {
    const { messageId, data } = envelope.message;
    await notification(em, 'google', messageId, data, async () => {
      const result = (outcome: string, type: string): NotificationResult => ({ outcome, type, purchaseId: null });
      let parsed;
      try {
        parsed = RTDN_DATA.parse(JSON.parse(Buffer.from(data, 'base64').toString('utf8')));
      } catch {
        return result('malformed', 'unknown');
      }
      const pkg = config.GOOGLE_PLAY_PACKAGE_NAME;
      if (pkg === undefined || parsed.packageName !== pkg) return result('ignored', 'other_package');
      if (parsed.testNotification !== undefined) return result('test', 'test');
      const eventTime = parsed.eventTimeMillis === undefined ? null : new Date(Number(parsed.eventTimeMillis));
      const sub = parsed.subscriptionNotification;
      if (sub !== undefined) {
        const known = await em.count(StorePurchaseSchema, { platform: 'google', storePurchaseId: sub.purchaseToken });
        if (known === 0) return firstGooglePurchase(em, sub.purchaseToken);
        const read = () => play.getSubscription(sub.purchaseToken);
        return resync(em, 'google', sub.purchaseToken, read, 'notification', 'subscription', eventTime);
      }
      const voided = parsed.voidedPurchaseNotification;
      if (voided?.productType === VOIDED_SUBSCRIPTION) return revoke(em, 'google', voided.purchaseToken, eventTime);
      return result('ignored', voided === undefined ? 'other' : 'voided_other');
    });
  }

  /** Refund or chargeback: access ends at once and stays ended (see `resync`). */
  async function revoke(
    em: EntityManager,
    platform: StorePlatform,
    storeId: string,
    eventTime: Date | null,
  ): Promise<NotificationResult> {
    return em.transactional(async (tem) => {
      await lockPurchase(tem, platform, storeId);
      const purchase = await tem.findOne(StorePurchaseSchema, { platform, storePurchaseId: storeId });
      if (purchase === null) return { outcome: 'unknown_purchase', type: 'voided', purchaseId: null };
      purchase.state = 'revoked';
      purchase.revokedAt = eventTime ?? now();
      // A deleted account only gets the purchase state: no entitlement rows or events.
      if (await isDeleted(tem, purchase.user.id)) return { outcome: 'revoked', type: 'voided', purchaseId: purchase.id };
      await lockUser(tem, purchase.user.id);
      await recomputeStoreEntitlement(tem, purchase.user.id, 'notification', 'voided', now());
      return { outcome: 'revoked', type: 'voided', purchaseId: purchase.id };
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
      const result = (outcome: string): NotificationResult => ({ outcome, type: note.type, purchaseId: null });
      if (note.type === 'TEST') return result('test');
      if (id === null || note.type === 'CONSUMPTION_REQUEST') return result('ignored');
      return resync(em, 'apple', id, () => apple.getSnapshot(id), 'notification', note.type, note.eventTime);
    });
  }

  /** The matching purchases, never more than [size] in memory: each page starts after the last id. */
  async function* pages(em: EntityManager, size: number, where: FilterQuery<PurchaseRow>): AsyncGenerator<PurchaseRow> {
    let after: string | undefined;
    for (;;) {
      const page = await em
        .fork()
        .find(StorePurchaseSchema, { $and: [where, after === undefined ? {} : { id: { $gt: after } }] } as FilterQuery<PurchaseRow>, {
          orderBy: { id: 'asc' },
          limit: size,
        });
      yield* page;
      if (page.length < size) return;
      after = page[page.length - 1]!.id;
    }
  }

  /** Daily job: re-verify live purchases, retry acknowledgements, expire lapsed rows. */
  async function reconcile(em: EntityManager, pageSize = 200): Promise<ReconcileResult> {
    const result: ReconcileResult = { checked: 0, failed: 0, acknowledged: 0, expired: 0, purged: 0 };
    // Live rows, plus Apple rows revoked in the last year (a resubscribe keeps the same id). Never deleted accounts.
    const since = new Date(now().getTime() - 365 * 86_400_000);
    const live = pages(em, pageSize, {
      user: { deletedAt: null },
      $or: [
        { state: { $nin: ['expired', 'revoked'] } },
        { platform: 'apple', state: 'revoked', revokedAt: { $gt: since } },
      ],
    });
    for await (const { platform, storePurchaseId } of live) {
      result.checked++;
      const read = () => (platform === 'google' ? play.getSubscription(storePurchaseId) : apple.getSnapshot(storePurchaseId));
      try {
        const snap = await read();
        // A fork per purchase: a transaction's rows would otherwise stay in `em`.
        await em.fork().transactional(async (tem) => {
          await lockPurchase(tem, platform, storePurchaseId);
          const purchase = await tem.findOneOrFail(StorePurchaseSchema, { platform, storePurchaseId });
          if (purchase.state === 'revoked' && !reinstates(purchase, snap)) return;
          await applySnapshot(tem, purchase, snap, 'reconcile', 'reconcile');
        });
      } catch {
        result.failed++;
      }
    }
    for await (const purchase of pages(em, pageSize, { platform: 'google', acknowledgedAt: null, user: { deletedAt: null } })) {
      if (await acknowledgeGoogle(em.fork(), purchase.storePurchaseId)) result.acknowledged++;
    }
    await em.transactional(async (tem) => {
      result.expired = await expireLapsed(tem, now(), 'reconcile');
    });
    const cutoff = new Date(now().getTime() - NOTIFICATION_RETENTION_DAYS * 86_400_000);
    const purged = await em.execute(
      'update store_notifications set signed_payload = null, updated_at = now() where signed_payload is not null and received_at < ? returning id',
      [cutoff],
    );
    result.purged = purged.length;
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

type PurchaseRow = InferEntity<typeof StorePurchaseSchema>;
export type BillingService = ReturnType<typeof createBillingService>;

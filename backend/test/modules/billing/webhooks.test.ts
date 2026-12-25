import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { StoreError } from '../../../src/modules/billing/store.js';
import {
  appleFixture,
  billingHarness,
  googleFixture,
  PACKAGE,
  RTDN_AUDIENCE,
  RTDN_EMAIL,
  NOW,
  type BillingHarness,
} from '../../support/billing.js';
import { createUser } from '../../support/users.js';

let h: BillingHarness;
let n = 0;

beforeAll(async () => {
  h = await billingHarness();
});
afterAll(() => h.close());
beforeEach(() => {
  h.oidc.claims = { email: RTDN_EMAIL, emailVerified: true };
  h.oidc.calls = [];
});

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => h.db.orm.em.fork().execute(query, params);
const fresh = async () => (await createUser(h.db.orm.em.fork())).id;

function envelope(messageId: string, data: unknown, rawData?: string) {
  const encoded = rawData ?? Buffer.from(JSON.stringify(data)).toString('base64');
  return { message: { data: encoded, messageId, publishTime: '2026-12-06T12:00:00Z', attributes: {} }, subscription: 'projects/p/subscriptions/s' };
}
const post = (body: unknown, auth: string | null = 'Bearer push-token') => {
  const req = request(h.app).post('/v1/webhooks/google-rtdn');
  return (auth === null ? req : req.set('Authorization', auth)).send(body as object);
};
const subNote = (purchaseToken: string) => ({
  version: '1.0',
  packageName: PACKAGE,
  eventTimeMillis: '1796558400000',
  subscriptionNotification: { version: '1.0', notificationType: 4, purchaseToken, subscriptionId: 'premium_monthly' },
});
async function owned(state = 'active') {
  const u = await fresh();
  const t = `rtdn-token-${++n}`;
  h.play.subs.set(t, googleFixture(state, u));
  const res = await request(h.app)
    .post('/v1/purchases/google')
    .set('Authorization', await h.bearer(u))
    .send({ productId: 'premium_monthly', purchaseToken: t });
  expect(res.status).toBe(200);
  return { u, t };
}
const entitlementState = async (u: string) =>
  (await sql("select state from entitlements where user_id = ? and source = 'store'", [u]))[0]?.state;

describe('POST /v1/webhooks/google-rtdn authentication', () => {
  it('rejects a missing bearer, a failing token, a wrong sender, an unverified email', async () => {
    const body = envelope('m-auth', subNote('x'));
    expect((await post(body, null)).status).toBe(401);
    expect((await post(body, 'Basic abc')).status).toBe(401);
    h.oidc.claims = new Error('bad signature');
    expect((await post(body)).status).toBe(401);
    h.oidc.claims = { email: 'someone@else.com', emailVerified: true };
    expect((await post(body)).status).toBe(401);
    h.oidc.claims = { email: RTDN_EMAIL, emailVerified: false };
    expect((await post(body)).status).toBe(401);
    h.oidc.claims = { email: null, emailVerified: true };
    expect((await post(body)).status).toBe(401);
    expect((await sql("select count(*)::int as c from store_notifications where message_id = 'm-auth'"))[0].c).toBe(0);
  });

  it('verifies the audience from config', async () => {
    await post(envelope('m-aud', { packageName: PACKAGE, testNotification: { version: '1.0' } }));
    expect(h.oidc.calls).toEqual([{ bearer: 'push-token', audience: RTDN_AUDIENCE }]);
  });

  it('fails closed when audience or service account is not configured', async () => {
    const open = await billingHarness({ GOOGLE_RTDN_AUDIENCE: undefined });
    try {
      const res = await request(open.app)
        .post('/v1/webhooks/google-rtdn')
        .set('Authorization', 'Bearer t')
        .send(envelope('m-cfg', {}));
      expect(res.status).toBe(401);
      expect(open.oidc.calls).toEqual([]);
    } finally {
      await open.close();
    }
  });

  it('rejects a malformed envelope', async () => {
    expect((await post({ nothing: true })).status).toBe(400);
    expect((await post({ message: { messageId: 'x' } })).status).toBe(400);
  });
});

describe('POST /v1/webhooks/google-rtdn processing', () => {
  it('re-reads the store and applies the new state', async () => {
    const { u, t } = await owned();
    h.play.subs.set(t, googleFixture('expired', u));
    const res = await post(envelope(`m-${++n}`, subNote(t)));
    expect(res.status).toBe(204);
    expect(await entitlementState(u)).toBe('expired');
    const events = await sql('select from_state, to_state, actor from entitlement_events where user_id = ? order by at desc, created_at desc', [u]);
    expect(events.map((e) => e.to_state)).toContain('expired');
    expect(events.some((e) => e.actor === 'notification')).toBe(true);
  });

  it('redelivery of the same message id is a no-op', async () => {
    const { u, t } = await owned();
    const id = `m-${++n}`;
    h.play.subs.set(t, googleFixture('on-hold', u));
    await post(envelope(id, subNote(t)));
    expect(await entitlementState(u)).toBe('on_hold');
    const calls = h.play.calls;
    // The store state changes again, but this message id was processed already.
    h.play.subs.set(t, googleFixture('active', u));
    const again = await post(envelope(id, subNote(t)));
    expect(again.status).toBe(204);
    expect(h.play.calls).toBe(calls);
    expect(await entitlementState(u)).toBe('on_hold');
    const rows = await sql('select outcome, processed_at from store_notifications where message_id = ?', [id]);
    expect(rows).toHaveLength(1);
    expect(rows[0].outcome).toBe('applied');
    expect(rows[0].processed_at).not.toBeNull();
  });

  it('an RTDN after verify never downgrades: the store state, not the message, decides', async () => {
    const { u, t } = await owned();
    // A delayed "expired" style notification arrives, but the store still says active.
    await post(envelope(`m-${++n}`, { ...subNote(t), subscriptionNotification: { notificationType: 13, purchaseToken: t } }));
    expect(await entitlementState(u)).toBe('active');
  });

  it('keeps the raw payload and marks unknown purchases processed', async () => {
    const id = `m-${++n}`;
    const body = envelope(id, subNote('never-posted'));
    expect((await post(body)).status).toBe(204);
    const [row] = await sql('select signed_payload, outcome from store_notifications where message_id = ?', [id]);
    expect(row.signed_payload).toBe(body.message.data);
    expect(row.outcome).toBe('unknown_purchase');
  });

  it('answers test notifications, other packages and malformed data without touching state', async () => {
    const out = async (id: string, body: unknown, raw?: string) => {
      expect((await post(envelope(id, body, raw))).status).toBe(204);
      return (await sql('select outcome from store_notifications where message_id = ?', [id]))[0].outcome;
    };
    expect(await out(`m-${++n}`, { packageName: PACKAGE, testNotification: { version: '1.0' } })).toBe('test');
    expect(await out(`m-${++n}`, { ...subNote('x'), packageName: 'com.other.app' })).toBe('ignored');
    expect(await out(`m-${++n}`, { packageName: PACKAGE, oneTimeProductNotification: { purchaseToken: 'x' } })).toBe('ignored');
    expect(await out(`m-${++n}`, null, Buffer.from('not json').toString('base64'))).toBe('malformed');
    expect(await out(`m-${++n}`, { packageName: PACKAGE, subscriptionNotification: { purchaseToken: '' } })).toBe('malformed');
  });

  it('a voided subscription purchase revokes access at once; a voided one-time product does not', async () => {
    const { u, t } = await owned();
    const voided = (productType: number) => ({ packageName: PACKAGE, voidedPurchaseNotification: { purchaseToken: t, orderId: 'GPA.1', productType, refundType: 1 } });
    const id1 = `m-${++n}`;
    await post(envelope(id1, voided(2)));
    expect(await entitlementState(u)).toBe('active');
    expect((await sql('select outcome from store_notifications where message_id = ?', [id1]))[0].outcome).toBe('ignored');
    const id2 = `m-${++n}`;
    await post(envelope(id2, voided(1)));
    expect(await entitlementState(u)).toBe('revoked');
    expect((await sql('select state from store_purchases where store_purchase_id = ?', [t]))[0].state).toBe('revoked');
    const view = await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(u));
    expect(view.body.premium).toBe(false);
  });

  it('a voided notification for an unknown purchase is processed and ignored', async () => {
    const id = `m-${++n}`;
    await post(envelope(id, { packageName: PACKAGE, voidedPurchaseNotification: { purchaseToken: 'ghost', productType: 1 } }));
    expect((await sql('select outcome from store_notifications where message_id = ?', [id]))[0].outcome).toBe('unknown_purchase');
  });

  it('a store outage returns 503 so Pub/Sub retries, and the retry then succeeds', async () => {
    const { u, t } = await owned();
    const id = `m-${++n}`;
    h.play.failures.set(t, new StoreError('unavailable'));
    h.play.subs.set(t, googleFixture('expired', u));
    expect((await post(envelope(id, subNote(t)))).status).toBe(503);
    expect((await sql('select processed_at from store_notifications where message_id = ?', [id]))[0].processed_at).toBeNull();
    expect(await entitlementState(u)).toBe('active');
    h.play.failures.delete(t);
    expect((await post(envelope(id, subNote(t)))).status).toBe(204);
    expect(await entitlementState(u)).toBe('expired');
    expect((await sql('select processed_at from store_notifications where message_id = ?', [id]))[0].processed_at).not.toBeNull();
  });

  it('a purchase the store now rejects changes nothing', async () => {
    const { u, t } = await owned();
    const id = `m-${++n}`;
    h.play.subs.delete(t);
    expect((await post(envelope(id, subNote(t)))).status).toBe(204);
    expect((await sql('select outcome from store_notifications where message_id = ?', [id]))[0].outcome).toBe('store_rejected');
    expect(await entitlementState(u)).toBe('active');
  });

  it('handles parallel deliveries of one message', async () => {
    const { u, t } = await owned();
    const id = `m-${++n}`;
    h.play.subs.set(t, googleFixture('expired', u));
    const results = await Promise.all([post(envelope(id, subNote(t))), post(envelope(id, subNote(t))), post(envelope(id, subNote(t)))]);
    expect(results.map((r) => r.status)).toEqual([204, 204, 204]);
    expect(await entitlementState(u)).toBe('expired');
    expect((await sql('select count(*)::int as c from store_notifications where message_id = ?', [id]))[0].c).toBe(1);
    expect((await sql("select count(*)::int as c from entitlement_events where user_id = ? and to_state = 'expired'", [u]))[0].c).toBe(1);
  });
});

describe('a first purchase the app never posted', () => {
  const purchased = (token: string) => post(envelope(`m-${++n}`, subNote(token)));
  const rows = (token: string) => sql('select user_id, acknowledged_at from store_purchases where store_purchase_id = ?', [token]);
  function bought(link: string, state = 'active') {
    const t = `rtdn-first-${++n}`;
    h.play.subs.set(t, googleFixture(state, link));
    return t;
  }

  it('is granted to the linked account and acknowledged', async () => {
    const u = await fresh();
    const t = bought(u);
    expect((await purchased(t)).status).toBe(204);
    expect(await entitlementState(u)).toBe('active');
    expect(h.play.acked).toContain(t);
    const [row] = await rows(t);
    expect(row.user_id).toBe(u);
    expect(row.acknowledged_at).not.toBeNull();
    expect((await sql('select outcome from store_notifications where purchase_id is not null order by received_at desc limit 1'))[0].outcome).toBe('granted');
  });

  it('is granted when it was bought again from the Play Store, which names the account only in the expired plan', async () => {
    const u = await fresh();
    const t = bought(u);
    const raw = h.play.subs.get(t)!;
    raw.outOfAppPurchaseContext = { expiredExternalAccountIdentifiers: raw.externalAccountIdentifiers!, expiredPurchaseToken: 'expired-token' };
    delete raw.externalAccountIdentifiers;
    await purchased(t);
    expect(await entitlementState(u)).toBe('active');
    expect(h.play.acked).toContain(t);
    expect(JSON.stringify(await sql('select raw_last_verified from store_purchases where store_purchase_id = ?', [t]))).not.toContain('expired-token');

    // Google drops the context once it is acknowledged: the owner can still restore, nobody else can.
    delete raw.outOfAppPurchaseContext;
    const verify = async (userId: string) =>
      request(h.app)
        .post('/v1/purchases/google')
        .set('Authorization', await h.bearer(userId))
        .send({ productId: 'premium_monthly', purchaseToken: t });
    expect((await verify(u)).body).toMatchObject({ premium: true, state: 'active' });
    const other = await verify(await fresh());
    expect(other.status).toBe(409);
    expect(other.body.error).toBe('purchase_owned');
  });

  it('is granted without a second acknowledgement when Play already has one', async () => {
    const u = await fresh();
    const t = bought(u);
    h.play.subs.get(t)!.acknowledgementState = 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED';
    await purchased(t);
    expect(await entitlementState(u)).toBe('active');
    expect(h.play.acked).not.toContain(t);
  });

  it('is left alone without a live linked account, access, or an acceptable purchase', async () => {
    const gone = await fresh();
    await sql('update users set deleted_at = now() where id = ?', [gone]);
    const unlinked = bought('x');
    delete h.play.subs.get(unlinked)!.externalAccountIdentifiers;
    const otherProduct = bought(await fresh());
    h.play.subs.get(otherProduct)!.lineItems![0]!.productId = 'something_else';
    const tokens = [
      unlinked,
      bought('not-a-user-id'),
      bought('00000000-0000-4000-8000-000000000000'),
      bought(gone),
      bought(await fresh(), 'pending'),
      bought(await fresh(), 'expired'),
      otherProduct,
      'never-known-to-play',
    ];
    for (const t of tokens) {
      expect((await purchased(t)).status).toBe(204);
      expect(await rows(t)).toEqual([]);
      expect(h.play.acked).not.toContain(t);
    }
  });

  it('fails on a database error so Pub/Sub retries', async () => {
    const u = await fresh();
    const t = bought(u);
    const body = envelope(`m-${++n}`, subNote(t));
    await sql("create function refuse() returns trigger language plpgsql as $$ begin raise exception 'down'; end $$");
    await sql('create trigger refuse before insert on store_purchases for each row execute function refuse()');
    try {
      expect((await post(body)).status).toBe(500);
    } finally {
      await sql('drop function refuse() cascade');
    }
    expect((await post(body)).status).toBe(204);
    expect(await entitlementState(u)).toBe('active');
  });

  it('answers 503 during a store outage so Pub/Sub retries, then grants', async () => {
    const u = await fresh();
    const t = bought(u);
    const body = envelope(`m-${++n}`, subNote(t));
    h.play.failures.set(t, new StoreError('unavailable'));
    expect((await post(body)).status).toBe(503);
    h.play.failures.delete(t);
    expect((await post(body)).status).toBe(204);
    expect(await entitlementState(u)).toBe('active');
  });
});

describe('revocation is sticky', () => {
  const at = (offsetMs: number) => String(NOW.getTime() + offsetMs);
  const voided = (t: string, eventTimeMillis: string) => ({
    packageName: PACKAGE,
    eventTimeMillis,
    voidedPurchaseNotification: { purchaseToken: t, orderId: 'GPA.1', productType: 1 },
  });
  const sub = (t: string, eventTimeMillis: string) => ({ ...subNote(t), eventTimeMillis });

  it('a stale or same-age notification cannot reinstate a revoked Google purchase; a newer one can', async () => {
    const { u, t } = await owned();
    await post(envelope(`m-${++n}`, voided(t, at(0))));
    expect(await entitlementState(u)).toBe('revoked');
    // Store still says active (a delayed, out-of-order message): stays revoked.
    for (const [offset, label] of [[-60_000, 'older'], [0, 'same']] as const) {
      const id = `m-${++n}`;
      expect((await post(envelope(id, sub(t, at(offset))))).status).toBe(204);
      expect(await entitlementState(u)).toBe('revoked');
      expect((await sql('select outcome from store_notifications where message_id = ?', [id]))[0].outcome).toBe('revoked_sticky');
      expect(label).toBeTruthy();
    }
    // No event time at all: cannot prove it is newer.
    await post(envelope(`m-${++n}`, subNote(t)));
    expect(await entitlementState(u)).toBe('revoked');
    // Newer event and the store says access is back: reinstated.
    await post(envelope(`m-${++n}`, sub(t, at(60_000))));
    expect(await entitlementState(u)).toBe('active');
    expect((await sql('select revoked_at from store_purchases where store_purchase_id = ?', [t]))[0].revoked_at).toBeNull();
  });

  it('a newer event while the store still says expired stays revoked', async () => {
    const { u, t } = await owned();
    await post(envelope(`m-${++n}`, voided(t, at(0))));
    h.play.subs.set(t, googleFixture('expired', u));
    await post(envelope(`m-${++n}`, sub(t, at(60_000))));
    expect(await entitlementState(u)).toBe('revoked');
  });

  it('an Apple refund reversal reinstates only with a newer event time', async () => {
    const u = await fresh();
    const f = appleFixture('active', u);
    f.transaction.originalTransactionId = `apple-sticky-${u}`;
    h.apple.add(`jws-${u}`, f);
    await request(h.app).post('/v1/purchases/apple').set('Authorization', await h.bearer(u)).send({ signedTransactionInfo: `jws-${u}` });
    const id = `apple-sticky-${u}`;
    const send = (payload: string, uuid: string, type: string, eventTime: Date) => {
      h.apple.notifications.set(payload, { uuid, type, originalTransactionId: id, eventTime });
      return request(h.app).post('/v1/webhooks/apple').send({ signedPayload: payload });
    };
    f.transaction.revocationDate = 1796600000000;
    await send('p1', `u1-${id}`, 'REFUND', NOW);
    expect(await entitlementState(u)).toBe('revoked');
    delete f.transaction.revocationDate;
    await send('p2', `u2-${id}`, 'REFUND_REVERSED', new Date(NOW.getTime() - 1000));
    expect(await entitlementState(u)).toBe('revoked');
    await send('p3', `u3-${id}`, 'REFUND_REVERSED', new Date(NOW.getTime() + 1000));
    expect(await entitlementState(u)).toBe('active');
  });
});

describe('notification bookkeeping', () => {
  it('keeps type and purchase link next to the outcome', async () => {
    const { t } = await owned();
    const id = `m-${++n}`;
    await post(envelope(id, subNote(t)));
    const [row] = await sql('select notification_type, purchase_id, outcome from store_notifications where message_id = ?', [id]);
    const [purchase] = await sql('select id from store_purchases where store_purchase_id = ?', [t]);
    expect(row).toMatchObject({ notification_type: 'subscription', purchase_id: purchase.id, outcome: 'applied' });
  });
});

describe('POST /v1/webhooks/apple', () => {
  const postApple = (body: unknown) => request(h.app).post('/v1/webhooks/apple').send(body as object);
  async function appleOwned() {
    const u = await fresh();
    const f = appleFixture('active', u);
    f.transaction.originalTransactionId = `apple-hook-${u}`;
    h.apple.add(`jws-${u}`, f);
    const res = await request(h.app)
      .post('/v1/purchases/apple')
      .set('Authorization', await h.bearer(u))
      .send({ signedTransactionInfo: `jws-${u}` });
    expect(res.status).toBe(200);
    return { u, f, id: `apple-hook-${u}` };
  }
  const note = (payload: string, uuid: string, type: string, originalTransactionId: string | null, eventTime: Date | null = null) =>
    h.apple.notifications.set(payload, { uuid, type, originalTransactionId, eventTime });

  it('rejects a body that is not a signed payload', async () => {
    expect((await postApple({})).status).toBe(400);
    expect((await postApple({ signedPayload: 'x', extra: 1 })).status).toBe(400);
  });

  it('rejects a forged payload (400) and maps a verifier outage to 503', async () => {
    expect((await postApple({ signedPayload: 'forged' })).body.error).toBe('invalid_notification');
    h.apple.notifications.set('flaky', new Error('network'));
    expect((await postApple({ signedPayload: 'flaky' })).status).toBe(503);
    h.apple.notifications.set('down', new StoreError('unavailable'));
    expect((await postApple({ signedPayload: 'down' })).status).toBe(503);
  });

  it('REFUND revokes access; the state comes from the store, not the notification', async () => {
    const { u, f, id } = await appleOwned();
    f.transaction.revocationDate = 1796600000000;
    note('jws-refund', `uuid-${id}`, 'REFUND', id);
    expect((await postApple({ signedPayload: 'jws-refund' })).status).toBe(204);
    expect(await entitlementState(u)).toBe('revoked');
  });

  it('renewals extend, redelivery is a no-op', async () => {
    const { u, f, id } = await appleOwned();
    f.transaction.expiresDate = 1830000000000;
    note('jws-renew', `uuid-renew-${id}`, 'DID_RENEW', id);
    await postApple({ signedPayload: 'jws-renew' });
    const view = await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(u));
    expect(view.body.expiresAt).toBe(new Date(1830000000000).toISOString());
    const calls = h.apple.calls;
    f.transaction.expiresDate = 1840000000000;
    await postApple({ signedPayload: 'jws-renew' });
    expect(h.apple.calls).toBe(calls);
    const again = await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(u));
    expect(again.body.expiresAt).toBe(view.body.expiresAt);
  });

  it('expiry and billing retry follow the store', async () => {
    const { u, f, id } = await appleOwned();
    f.status = 3;
    f.transaction.expiresDate = 1796640000000;
    note('jws-fail', `uuid-fail-${id}`, 'DID_FAIL_TO_RENEW', id);
    await postApple({ signedPayload: 'jws-fail' });
    expect(await entitlementState(u)).toBe('on_hold');
  });

  it('TEST, CONSUMPTION_REQUEST, missing transaction and unknown purchases are acknowledged', async () => {
    const { id } = await appleOwned();
    const outcome = async (uuid: string) => (await sql('select outcome from store_notifications where message_id = ?', [uuid]))[0].outcome;
    note('p-test', 'uuid-test', 'TEST', null);
    note('p-consume', 'uuid-consume', 'CONSUMPTION_REQUEST', id);
    note('p-none', 'uuid-none', 'EXPIRED', null);
    note('p-ghost', 'uuid-ghost', 'DID_RENEW', 'apple-never-posted');
    for (const p of ['p-test', 'p-consume', 'p-none', 'p-ghost']) expect((await postApple({ signedPayload: p })).status).toBe(204);
    expect(await outcome('uuid-test')).toBe('test');
    expect(await outcome('uuid-consume')).toBe('ignored');
    expect(await outcome('uuid-none')).toBe('ignored');
    expect(await outcome('uuid-ghost')).toBe('unknown_purchase');
  });

  it('a store outage while re-reading returns 503', async () => {
    const { id } = await appleOwned();
    h.apple.failures.set(id, new StoreError('unavailable'));
    note('p-out', `uuid-out-${id}`, 'DID_RENEW', id);
    expect((await postApple({ signedPayload: 'p-out' })).status).toBe(503);
  });
});

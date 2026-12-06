import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { StoreError } from '../../../src/modules/billing/store.js';
import { appleFixture, billingHarness, googleFixture, type BillingHarness } from '../../support/billing.js';
import { createUser } from '../../support/users.js';

let h: BillingHarness;
let alice: string;
let bob: string;
let n = 0;

beforeAll(async () => {
  h = await billingHarness();
  const em = h.db.orm.em.fork();
  bob = (await createUser(em)).id;
});
afterAll(() => h.close());
beforeEach(async () => {
  alice = await fresh();
  h.play.calls = 0;
  h.play.ackFails = false;
  h.play.acked = [];
  h.apple.calls = 0;
});

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => h.db.orm.em.fork().execute(query, params);
/** A fresh user per test: purchases are limited to 10 a minute per user. */
const fresh = async () => (await createUser(h.db.orm.em.fork())).id;
const token = () => `google-token-${++n}`;

async function postGoogle(userId: string, body: Record<string, unknown>) {
  return request(h.app).post('/v1/purchases/google').set('Authorization', await h.bearer(userId)).send(body);
}
async function postApple(userId: string, body: Record<string, unknown>) {
  return request(h.app).post('/v1/purchases/apple').set('Authorization', await h.bearer(userId)).send(body);
}

describe('POST /v1/purchases/google', () => {
  it('requires a session', async () => {
    const res = await request(h.app).post('/v1/purchases/google').send({ productId: 'premium_monthly', purchaseToken: 't' });
    expect(res.status).toBe(401);
  });

  it('verifies with the store, grants premium, acknowledges, writes the audit event', async () => {
    const t = token();
    h.play.subs.set(t, googleFixture('active', alice));
    const res = await postGoogle(alice, { productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ premium: true, source: 'store', expiresAt: '2027-01-05T11:00:00.000Z', state: 'active' });
    expect(h.play.acked).toEqual([t]);
    const [row] = await sql('select state, product_id, account_link, acknowledged_at, environment from store_purchases where store_purchase_id = ?', [t]);
    expect(row).toMatchObject({ state: 'active', product_id: 'premium_monthly', account_link: alice, environment: 'production' });
    expect(row.acknowledged_at).not.toBeNull();
    const events = await sql(
      'select from_state, to_state, reason, actor from entitlement_events where user_id = ? order by created_at desc limit 1',
      [alice],
    );
    expect(events[0]).toMatchObject({ from_state: 'none', to_state: 'active', actor: 'verify' });
  });

  it('accepts the yearly product', async () => {
    const t = token();
    const raw = googleFixture('active', bob);
    (raw.lineItems ?? [])[0]!.productId = 'premium_yearly';
    h.play.subs.set(t, raw);
    const res = await postGoogle(bob, { productId: 'premium_yearly', purchaseToken: t });
    expect(res.status).toBe(200);
    expect(res.body.premium).toBe(true);
  });

  it('is idempotent: the same token twice is one row, one acknowledgement, one event', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    h.play.subs.set(t, googleFixture('active', u));
    const first = await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t });
    const second = await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t });
    expect(second.status).toBe(200);
    expect(second.body).toEqual(first.body);
    expect(h.play.acked).toEqual([t]);
    expect((await sql('select count(*)::int as c from store_purchases where store_purchase_id = ?', [t]))[0].c).toBe(1);
    expect((await sql('select count(*)::int as c from entitlement_events where user_id = ?', [u]))[0].c).toBe(1);
  });

  it('parallel posts of one token by one user make one row', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    h.play.subs.set(t, googleFixture('active', u));
    const results = await Promise.all(
      Array.from({ length: 5 }, () => postGoogle(u, { productId: 'premium_monthly', purchaseToken: t })),
    );
    expect(results.map((r) => r.status)).toEqual([200, 200, 200, 200, 200]);
    expect((await sql('select count(*)::int as c from store_purchases where store_purchase_id = ?', [t]))[0].c).toBe(1);
    expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [u]))[0].c).toBe(1);
    expect((await sql('select count(*)::int as c from entitlement_events where user_id = ?', [u]))[0].c).toBe(1);
  });

  it('a purchase linked to another account is 409 purchase_owned, also in parallel', async () => {
    const a = (await createUser(h.db.orm.em.fork())).id;
    const b = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => {});
    h.play.subs.set(t, googleFixture('active', a));
    const [ra, rb] = await Promise.all([
      postGoogle(a, { productId: 'premium_monthly', purchaseToken: t }),
      postGoogle(b, { productId: 'premium_monthly', purchaseToken: t }),
    ]);
    expect(ra.status).toBe(200);
    expect(rb.status).toBe(409);
    expect(rb.body.error).toBe('purchase_owned');
    // Logged as a code word only: no user id, no purchase token (SECURITY section 4).
    expect(warn).toHaveBeenCalledWith('purchase_owned');
    expect(JSON.stringify(warn.mock.calls)).not.toContain(t);
    warn.mockRestore();
    expect((await sql('select count(*)::int as c from store_purchases where store_purchase_id = ?', [t]))[0].c).toBe(1);
    expect((await sql('select user_id from store_purchases where store_purchase_id = ?', [t]))[0].user_id).toBe(a);
    const later = await postGoogle(b, { productId: 'premium_monthly', purchaseToken: t });
    expect(later.status).toBe(409);
  });

  it('409 when the row is owned by someone else even if the store link matches the caller', async () => {
    const a = (await createUser(h.db.orm.em.fork())).id;
    const b = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    h.play.subs.set(t, googleFixture('active', a));
    expect((await postGoogle(a, { productId: 'premium_monthly', purchaseToken: t })).status).toBe(200);
    // The store now says the account link is b (for example after a support change).
    h.play.subs.set(t, googleFixture('active', b));
    const res = await postGoogle(b, { productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('purchase_owned');
    expect((await sql('select user_id from store_purchases where store_purchase_id = ?', [t]))[0].user_id).toBe(a);
  });

  it('rejects a purchase without an account link', async () => {
    const t = token();
    const raw = googleFixture('active', alice);
    delete raw.externalAccountIdentifiers;
    h.play.subs.set(t, raw);
    const res = await postGoogle(alice, { productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('account_link_missing');
  });

  it('validates the body strictly and rejects unknown products', async () => {
    expect((await postGoogle(alice, { productId: 'premium_monthly' })).status).toBe(400);
    expect((await postGoogle(alice, { productId: 'premium_monthly', purchaseToken: 't', premium: true })).status).toBe(400);
    const res = await postGoogle(alice, { productId: 'premium_lifetime', purchaseToken: 't' });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('unknown_product');
  });

  it('rejects a store answer for a different product than the app claims', async () => {
    const t = token();
    h.play.subs.set(t, googleFixture('active', alice));
    const res = await postGoogle(alice, { productId: 'premium_yearly', purchaseToken: t });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('invalid_purchase');
  });

  it('rejects a store answer with a product we do not sell', async () => {
    const t = token();
    const raw = googleFixture('active', alice);
    (raw.lineItems ?? [])[0]!.productId = 'premium_lifetime';
    h.play.subs.set(t, raw);
    const res = await postGoogle(alice, { productId: 'premium_lifetime', purchaseToken: t });
    expect(res.status).toBe(400);
  });

  it('rejects a token the store does not know, and maps an outage to 503', async () => {
    expect((await postGoogle(alice, { productId: 'premium_monthly', purchaseToken: 'nope' })).body.error).toBe('invalid_purchase');
    h.play.failures.set('outage', new StoreError('unavailable'));
    const res = await postGoogle(alice, { productId: 'premium_monthly', purchaseToken: 'outage' });
    expect(res.status).toBe(503);
    expect(res.body.error).toBe('store_unavailable');
    h.play.failures.set('boom', new Error('unexpected'));
    expect((await postGoogle(alice, { productId: 'premium_monthly', purchaseToken: 'boom' })).status).toBe(500);
  });

  it('never grants a pending purchase', async () => {
    const t = token();
    h.play.subs.set(t, googleFixture('pending', alice));
    const res = await postGoogle(alice, { productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('purchase_pending');
    expect((await sql('select count(*)::int as c from store_purchases where store_purchase_id = ?', [t]))[0].c).toBe(0);
  });

  it('a lapsed purchase is recorded without access', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    h.play.subs.set(t, googleFixture('expired', u));
    const res = await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t });
    expect(res.body).toMatchObject({ premium: false, state: 'expired', source: 'store' });
    expect(h.play.acked).toEqual([]);
  });

  it('a canceled purchase keeps access until it ends; grace too; on hold does not', async () => {
    for (const [name, premium, state] of [
      ['canceled', true, 'canceled'],
      ['grace', true, 'grace'],
      ['on-hold', false, 'on_hold'],
    ] as const) {
      const u = (await createUser(h.db.orm.em.fork())).id;
      const t = token();
      h.play.subs.set(t, googleFixture(name, u));
      const res = await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t });
      expect(res.body).toMatchObject({ premium, state });
    }
  });

  it('rejects sandbox purchases when sandbox is off', async () => {
    const strict = await billingHarness({ STORE_ALLOW_SANDBOX: false });
    try {
      const u = (await createUser(strict.db.orm.em.fork())).id;
      strict.play.subs.set('t', { ...googleFixture('active', u), testPurchase: {} });
      const res = await request(strict.app)
        .post('/v1/purchases/google')
        .set('Authorization', await strict.bearer(u))
        .send({ productId: 'premium_monthly', purchaseToken: 't' });
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('invalid_purchase');
    } finally {
      await strict.close();
    }
  });

  it('a failed acknowledgement does not fail the purchase; it stays unacknowledged for the job', async () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    const u = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    h.play.subs.set(t, googleFixture('active', u));
    h.play.ackFails = true;
    const res = await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(200);
    expect((await sql('select acknowledged_at from store_purchases where store_purchase_id = ?', [t]))[0].acknowledged_at).toBeNull();
    expect(warn).toHaveBeenCalledWith('acknowledge_failed', { platform: 'google' });
    warn.mockRestore();
  });

  it('an already acknowledged purchase is not acknowledged again', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    h.play.subs.set(t, googleFixture('grace', u));
    await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t });
    expect(h.play.acked).toEqual([]);
    expect((await sql('select acknowledged_at from store_purchases where store_purchase_id = ?', [t]))[0].acknowledged_at).not.toBeNull();
  });

  it('linkedPurchaseToken revokes the old purchase and its entitlement', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const oldToken = token();
    h.play.subs.set(oldToken, googleFixture('active', u));
    await postGoogle(u, { productId: 'premium_monthly', purchaseToken: oldToken });
    const newToken = token();
    const raw = { ...googleFixture('canceled', u), linkedPurchaseToken: oldToken };
    h.play.subs.set(newToken, raw);
    const res = await postGoogle(u, { productId: 'premium_monthly', purchaseToken: newToken });
    expect(res.body).toMatchObject({ premium: true, state: 'canceled' });
    const [old] = await sql('select state from store_purchases where store_purchase_id = ?', [oldToken]);
    expect(old.state).toBe('revoked');
    const [fresh] = await sql('select linked_purchase_id from store_purchases where store_purchase_id = ?', [newToken]);
    expect(fresh.linked_purchase_id).not.toBeNull();
    // Posting again leaves the already revoked old purchase alone.
    expect((await postGoogle(u, { productId: 'premium_monthly', purchaseToken: newToken })).status).toBe(200);
  });

  it('never revokes another account\'s purchase named by linkedPurchaseToken', async () => {
    const owner = await fresh();
    const other = await fresh();
    const oldToken = token();
    h.play.subs.set(oldToken, googleFixture('active', owner));
    await postGoogle(owner, { productId: 'premium_monthly', purchaseToken: oldToken });
    const newToken = token();
    h.play.subs.set(newToken, { ...googleFixture('active', other), linkedPurchaseToken: oldToken });
    expect((await postGoogle(other, { productId: 'premium_monthly', purchaseToken: newToken })).status).toBe(200);
    expect((await sql('select state from store_purchases where store_purchase_id = ?', [oldToken]))[0].state).toBe('active');
    expect((await sql('select linked_purchase_id from store_purchases where store_purchase_id = ?', [newToken]))[0].linked_purchase_id).toBeNull();
    const view = await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(owner));
    expect(view.body.premium).toBe(true);
  });

  it('ignores a linkedPurchaseToken we do not know', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const t = token();
    h.play.subs.set(t, { ...googleFixture('active', u), linkedPurchaseToken: 'unknown-old' });
    expect((await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t })).status).toBe(200);
  });

  it('is limited to 10 requests a minute per user', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const statuses: number[] = [];
    for (let i = 0; i < 11; i++) statuses.push((await postGoogle(u, { productId: 'premium_monthly', purchaseToken: 'x' })).status);
    expect(statuses.slice(0, 10).every((s) => s === 400)).toBe(true);
    expect(statuses[10]).toBe(429);
  });
});

describe('POST /v1/purchases/apple', () => {
  it('requires a session and a strict body', async () => {
    expect((await request(h.app).post('/v1/purchases/apple').send({ signedTransactionInfo: 'x' })).status).toBe(401);
    expect((await postApple(alice, {})).status).toBe(400);
    expect((await postApple(alice, { signedTransactionInfo: 'x', extra: 1 })).status).toBe(400);
  });

  it('verifies, grants premium, is idempotent on originalTransactionId', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const f = appleFixture('active', u);
    f.transaction.originalTransactionId = `apple-${u}`;
    h.apple.add('jws-a', f);
    const first = await postApple(u, { signedTransactionInfo: 'jws-a' });
    expect(first.status).toBe(200);
    expect(first.body).toEqual({ premium: true, source: 'store', expiresAt: '2027-12-06T11:00:00.000Z', state: 'active' });
    const second = await postApple(u, { signedTransactionInfo: 'jws-a' });
    expect(second.body).toEqual(first.body);
    expect((await sql("select count(*)::int as c from store_purchases where platform = 'apple' and store_purchase_id = ?", [`apple-${u}`]))[0].c).toBe(1);
  });

  it('two users and parallel posts: one row, the loser gets 409', async () => {
    const a = (await createUser(h.db.orm.em.fork())).id;
    const b = (await createUser(h.db.orm.em.fork())).id;
    const f = appleFixture('active', a);
    f.transaction.originalTransactionId = `apple-${a}`;
    h.apple.add('jws-shared', f);
    const results = await Promise.all([
      postApple(a, { signedTransactionInfo: 'jws-shared' }),
      postApple(b, { signedTransactionInfo: 'jws-shared' }),
      postApple(a, { signedTransactionInfo: 'jws-shared' }),
      postApple(b, { signedTransactionInfo: 'jws-shared' }),
    ]);
    expect(results.map((r) => r.status)).toEqual([200, 409, 200, 409]);
    expect(results[1]!.body.error).toBe('purchase_owned');
    expect((await sql("select count(*)::int as c from store_purchases where store_purchase_id = ?", [`apple-${a}`]))[0].c).toBe(1);
  });

  it('rejects an appAccountToken of another user and a missing one', async () => {
    const f = appleFixture('active', bob);
    f.transaction.originalTransactionId = 'apple-link';
    h.apple.add('jws-link', f);
    expect((await postApple(alice, { signedTransactionInfo: 'jws-link' })).body.error).toBe('purchase_owned');
    const g = appleFixture('active', alice);
    g.transaction.originalTransactionId = 'apple-nolink';
    delete g.transaction.appAccountToken;
    h.apple.add('jws-nolink', g);
    expect((await postApple(alice, { signedTransactionInfo: 'jws-nolink' })).body.error).toBe('account_link_missing');
  });

  it('rejects an unknown or invalid signed transaction, and maps an outage to 503', async () => {
    expect((await postApple(alice, { signedTransactionInfo: 'forged' })).body.error).toBe('invalid_purchase');
    const f = appleFixture('active', alice);
    f.transaction.originalTransactionId = 'apple-down';
    h.apple.add('jws-down', f);
    h.apple.failures.set('apple-down', new StoreError('unavailable'));
    expect((await postApple(alice, { signedTransactionInfo: 'jws-down' })).status).toBe(503);
  });

  it('rejects a product we do not sell, and sandbox when sandbox is off', async () => {
    const f = appleFixture('active', alice);
    f.transaction.originalTransactionId = 'apple-product';
    f.transaction.productId = 'premium_lifetime';
    h.apple.add('jws-product', f);
    expect((await postApple(alice, { signedTransactionInfo: 'jws-product' })).body.error).toBe('unknown_product');

    const strict = await billingHarness({ STORE_ALLOW_SANDBOX: false });
    try {
      const u = (await createUser(strict.db.orm.em.fork())).id;
      const s = appleFixture('active', u);
      s.transaction.environment = 'Sandbox';
      strict.apple.add('jws-sb', s);
      const res = await request(strict.app)
        .post('/v1/purchases/apple')
        .set('Authorization', await strict.bearer(u))
        .send({ signedTransactionInfo: 'jws-sb' });
      expect(res.body.error).toBe('invalid_purchase');
    } finally {
      await strict.close();
    }
  });

  it('records a revoked purchase without access', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const f = appleFixture('active', u);
    f.transaction.originalTransactionId = `apple-rev-${u}`;
    f.transaction.revocationDate = 1796600000000;
    h.apple.add('jws-rev', f);
    const res = await postApple(u, { signedTransactionInfo: 'jws-rev' });
    expect(res.body).toMatchObject({ premium: false, state: 'revoked' });
  });
});

describe('no endpoint grants access from client-supplied fields', () => {
  it('ignores price, expiry, state and premium sent by the app', async () => {
    const u = (await createUser(h.db.orm.em.fork())).id;
    const res = await postGoogle(u, {
      productId: 'premium_monthly',
      purchaseToken: 'nope',
      premium: true,
      expiresAt: '2099-01-01T00:00:00Z',
      state: 'active',
    });
    expect(res.status).toBe(400);
    const view = await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(u));
    expect(view.body).toEqual({ premium: false, source: null, expiresAt: null, state: 'none' });
  });
});

describe('verify path keeps a revocation sticky', () => {
  it('a revoked purchase is not reinstated by posting it again, even if the store says active', async () => {
    const u = await fresh();
    const t = token();
    h.play.subs.set(t, googleFixture('active', u));
    expect((await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t })).body.premium).toBe(true);
    // A refund arrives (voided purchase notification).
    const data = { packageName: 'app.fincy', eventTimeMillis: String(Date.now()), voidedPurchaseNotification: { purchaseToken: t, orderId: 'GPA.1', productType: 1 } };
    const hook = await request(h.app)
      .post('/v1/webhooks/google-rtdn')
      .set('Authorization', 'Bearer push-token')
      .send({ message: { data: Buffer.from(JSON.stringify(data)).toString('base64'), messageId: `sticky-${u}` } });
    expect(hook.status).toBe(204);
    expect((await sql('select state from store_purchases where store_purchase_id = ?', [t]))[0].state).toBe('revoked');
    // The app posts the same token again; the store still reports it active.
    const again = await postGoogle(u, { productId: 'premium_monthly', purchaseToken: t });
    expect(again.status).toBe(200);
    expect(again.body).toMatchObject({ premium: false, state: 'revoked' });
    const [row] = await sql('select state, revoked_at from store_purchases where store_purchase_id = ?', [t]);
    expect(row.state).toBe('revoked');
    expect(row.revoked_at).not.toBeNull();
  });
});

import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createBillingService } from '../../../src/modules/billing/service.js';
import { appleFixture, billingHarness, googleFixture, NOW, PACKAGE, RTDN_EMAIL, type BillingHarness } from '../../support/billing.js';
import { createUser } from '../../support/users.js';

let h: BillingHarness;
let n = 0;
beforeAll(async () => {
  h = await billingHarness();
});
afterAll(() => h.close());

const em = () => h.db.orm.em.fork();
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => em().execute(query, params);
const fresh = async () => (await createUser(em())).id;
const reconcile = () => createBillingService({ config: h.config, verifiers: { play: h.play, apple: h.apple }, now: () => NOW }).reconcile(em());
const premium = async (u: string) => (await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(u))).body;

/** An Apple purchase that was refunded (revoked_at = NOW). Returns the fixture to edit the store's answer. */
async function refundedApple() {
  const u = await fresh();
  const id = `apple-c1-${++n}`;
  const f = appleFixture('active', u);
  f.transaction.originalTransactionId = id;
  h.apple.add(`jws-${id}`, f);
  const verify = async () =>
    request(h.app).post('/v1/purchases/apple').set('Authorization', await h.bearer(u)).send({ signedTransactionInfo: `jws-${id}` });
  expect((await verify()).body.premium).toBe(true);
  f.transaction.revocationDate = NOW.getTime() - 1000;
  expect((await verify()).body).toMatchObject({ premium: false, state: 'revoked' });
  delete f.transaction.revocationDate;
  return { u, id, f, verify };
}

describe('Apple refund then resubscribe (same originalTransactionId)', () => {
  it('verify reinstates when the transaction is newer than the revocation; restore returns premium', async () => {
    const { u, f, verify } = await refundedApple();
    // Older active reading: stays revoked.
    expect((await verify()).body).toMatchObject({ premium: false, state: 'revoked' });
    f.transaction.purchaseDate = NOW.getTime() + 3_600_000;
    expect((await verify()).body).toMatchObject({ premium: true, source: 'store', state: 'active' });
    expect((await premium(u)).premium).toBe(true);
  });

  it('reconcile reinstates a newer active snapshot and ignores an older one', async () => {
    const { u, id, f } = await refundedApple();
    await reconcile();
    expect((await premium(u)).premium).toBe(false);
    f.transaction.purchaseDate = NOW.getTime() + 3_600_000;
    await reconcile();
    expect((await premium(u)).premium).toBe(true);
    expect((await sql('select state, revoked_at from store_purchases where store_purchase_id = ?', [id]))[0]).toMatchObject({ state: 'active', revoked_at: null });
  });

  it('a snapshot without any time cannot reinstate', async () => {
    const { u, f, verify } = await refundedApple();
    delete f.transaction.purchaseDate;
    expect((await verify()).body.premium).toBe(false);
    expect((await premium(u)).state).toBe('revoked');
  });
});

describe('deleted users stay scrubbed', () => {
  async function deletedBuyer() {
    const u = await fresh();
    const t = `del-token-${++n}`;
    h.play.subs.set(t, googleFixture('active', u));
    const res = await request(h.app).post('/v1/purchases/google').set('Authorization', await h.bearer(u)).send({ productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(200);
    // What account deletion leaves behind.
    await sql('update users set deleted_at = now(), phone_e164 = null where id = ?', [u]);
    await sql('delete from entitlements where user_id = ?', [u]);
    await sql('update store_purchases set account_link = null, raw_last_verified = null where user_id = ?', [u]);
    return { u, t };
  }
  const assertScrubbed = async (u: string) => {
    expect((await sql('select account_link, raw_last_verified from store_purchases where user_id = ?', [u]))[0]).toEqual({ account_link: null, raw_last_verified: null });
    expect(await sql('select 1 from entitlements where user_id = ?', [u])).toHaveLength(0);
  };

  it('reconcile does not touch them', async () => {
    const { u, t } = await deletedBuyer();
    h.play.subs.set(t, googleFixture('on-hold', u));
    await reconcile();
    await assertScrubbed(u);
    expect((await sql('select state from store_purchases where user_id = ?', [u]))[0].state).toBe('active');
  });

  it('a webhook records the store state only', async () => {
    const { u, t } = await deletedBuyer();
    h.play.subs.set(t, googleFixture('expired', u));
    const data = { packageName: PACKAGE, eventTimeMillis: String(NOW.getTime()), subscriptionNotification: { purchaseToken: t } };
    const res = await request(h.app)
      .post('/v1/webhooks/google-rtdn')
      .set('Authorization', 'Bearer push-token')
      .send({ message: { data: Buffer.from(JSON.stringify(data)).toString('base64'), messageId: `del-${u}` } });
    expect(res.status).toBe(204);
    expect(h.oidc.claims).toEqual({ email: RTDN_EMAIL, emailVerified: true });
    await assertScrubbed(u);
    expect((await sql('select state from store_purchases where user_id = ?', [u]))[0].state).toBe('expired');
  });
});

describe('round 2', () => {
  async function buyer(fixture = 'active') {
    const u = await fresh();
    const t = `r2-token-${++n}`;
    h.play.subs.set(t, googleFixture(fixture, u));
    const res = await request(h.app).post('/v1/purchases/google').set('Authorization', await h.bearer(u)).send({ productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(200);
    return { u, t };
  }
  const deleteUser = async (u: string) => {
    await sql('update users set deleted_at = now(), phone_e164 = null where id = ?', [u]);
    await sql('delete from entitlements where user_id = ?', [u]);
  };

  it('a voided-purchase notification revokes the purchase of a deleted user without entitlement rows or events', async () => {
    const { u, t } = await buyer();
    await deleteUser(u);
    const events = (await sql('select 1 from entitlement_events where user_id = ?', [u])).length;
    const data = { packageName: PACKAGE, eventTimeMillis: String(NOW.getTime()), voidedPurchaseNotification: { purchaseToken: t, orderId: 'GPA.9', productType: 1 } };
    const res = await request(h.app)
      .post('/v1/webhooks/google-rtdn')
      .set('Authorization', 'Bearer push-token')
      .send({ message: { data: Buffer.from(JSON.stringify(data)).toString('base64'), messageId: `void-${u}` } });
    expect(res.status).toBe(204);
    expect((await sql('select state from store_purchases where user_id = ?', [u]))[0].state).toBe('revoked');
    expect(await sql('select 1 from entitlements where user_id = ?', [u])).toHaveLength(0);
    expect(await sql('select 1 from entitlement_events where user_id = ?', [u])).toHaveLength(events);
  });

  it('reconcile does not acknowledge purchases of deleted users', async () => {
    const { u, t } = await buyer();
    await sql('update store_purchases set acknowledged_at = null where user_id = ?', [u]);
    h.play.acked = [];
    await deleteUser(u);
    await reconcile();
    expect(h.play.acked).not.toContain(t);
    expect((await sql('select acknowledged_at from store_purchases where user_id = ?', [u]))[0].acknowledged_at).toBeNull();
  });

  it('re-reads revoked Apple purchases revoked up to a year ago, not older', async () => {
    const { u, id, f } = await refundedApple();
    f.transaction.purchaseDate = NOW.getTime() + 3_600_000;
    await sql("update store_purchases set revoked_at = ? where store_purchase_id = ?", [new Date(NOW.getTime() - 366 * 86_400_000), id]);
    await reconcile();
    expect((await premium(u)).premium).toBe(false);
    await sql("update store_purchases set revoked_at = ? where store_purchase_id = ?", [new Date(NOW.getTime() - 364 * 86_400_000), id]);
    await reconcile();
    expect((await premium(u)).premium).toBe(true);
  });
});

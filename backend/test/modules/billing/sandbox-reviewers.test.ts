import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { createBillingService } from '../../../src/modules/billing/service.js';
import { appleFixture, billingHarness, googleFixture, NOW, PACKAGE, type BillingHarness } from '../../support/billing.js';
import { createUser } from '../../support/users.js';

/** Production rules (sandbox off) with a reviewer list (DECISIONS #206). */
const reviewers: string[] = [];
let h: BillingHarness;
let reviewer: string;
let other: string;
let n = 0;

beforeAll(async () => {
  h = await billingHarness({ STORE_ALLOW_SANDBOX: false, STORE_REVIEWER_USER_IDS: reviewers });
});
afterAll(() => h.close());
beforeEach(async () => {
  reviewer = await fresh();
  other = await fresh();
  reviewers.splice(0, reviewers.length, reviewer);
});

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => h.db.orm.em.fork().execute(query, params);
const fresh = async () => (await createUser(h.db.orm.em.fork())).id;
const post = async (userId: string, path: string, body: object) =>
  request(h.app).post(`/v1/purchases/${path}`).set('Authorization', await h.bearer(userId)).send(body);
const premium = async (userId: string) =>
  (await request(h.app).get('/v1/entitlements').set('Authorization', await h.bearer(userId))).body.premium as boolean;

function googleTest(userId: string) {
  const t = `sandbox-token-${++n}`;
  h.play.subs.set(t, { ...googleFixture('active', userId), testPurchase: {} });
  return { t, body: { productId: 'premium_monthly', purchaseToken: t } };
}
function appleSandbox(userId: string) {
  const id = `sandbox-apple-${++n}`;
  const f = appleFixture('active', userId);
  f.transaction.originalTransactionId = id;
  f.transaction.environment = 'Sandbox';
  h.apple.add(`jws-${id}`, f);
  return { id, f, body: { signedTransactionInfo: `jws-${id}` } };
}
const rtdn = (purchaseToken: string, messageId: string) =>
  request(h.app)
    .post('/v1/webhooks/google-rtdn')
    .set('Authorization', 'Bearer push')
    .send({
      message: {
        messageId,
        data: Buffer.from(
          JSON.stringify({ packageName: PACKAGE, eventTimeMillis: String(NOW.getTime()), subscriptionNotification: { purchaseToken } }),
        ).toString('base64'),
      },
    });
const appleHook = (id: string, uuid: string) => {
  h.apple.notifications.set(uuid, { uuid, type: 'DID_RENEW', originalTransactionId: id, eventTime: NOW });
  return request(h.app).post('/v1/webhooks/apple').send({ signedPayload: uuid });
};
const reconcile = () =>
  createBillingService({ config: h.config, verifiers: { play: h.play, apple: h.apple }, now: () => NOW }).reconcile(h.db.orm.em.fork());

describe('sandbox purchases for store reviewers only', () => {
  it('a reviewer buys and restores with sandbox purchases on both stores, and nothing is logged', async () => {
    const logs = (['log', 'info', 'warn', 'error'] as const).map((m) => vi.spyOn(console, m).mockImplementation(() => {}));
    const g = googleTest(reviewer);
    const a = appleSandbox(reviewer);
    for (let restore = 0; restore < 2; restore++) {
      expect((await post(reviewer, 'google', g.body)).status).toBe(200);
      expect((await post(reviewer, 'apple', a.body)).status).toBe(200);
    }
    expect(await premium(reviewer)).toBe(true);
    for (const log of logs) {
      expect(JSON.stringify(log.mock.calls)).not.toContain(reviewer);
      log.mockRestore();
    }
  });

  it('anyone else is refused on verify and restore, as before', async () => {
    for (const [path, body] of [['google', googleTest(other).body], ['apple', appleSandbox(other).body]] as const) {
      const res = await post(other, path, body);
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('invalid_purchase');
    }
    expect(await premium(other)).toBe(false);
  });

  it('a first Google test purchase from a webhook grants a reviewer only', async () => {
    const mine = googleTest(reviewer);
    const theirs = googleTest(other);
    expect((await rtdn(mine.t, `first-${mine.t}`)).status).toBe(204);
    expect((await rtdn(theirs.t, `first-${theirs.t}`)).status).toBe(204);
    expect(await premium(reviewer)).toBe(true);
    expect(await premium(other)).toBe(false);
    expect((await sql('select count(*)::int as c from store_purchases where store_purchase_id = ?', [theirs.t]))[0].c).toBe(0);
  });

  it.each(['webhook', 'reconcile'])('%s stops granting once the account leaves the list', async (path) => {
    const g = googleTest(reviewer);
    const a = appleSandbox(reviewer);
    await post(reviewer, 'google', g.body);
    await post(reviewer, 'apple', a.body);
    // The store renews both far into the future.
    h.play.subs.get(g.t)!.lineItems![0]!.expiryTime = '2029-01-01T00:00:00Z';
    a.f.transaction.expiresDate = Date.parse('2029-01-01T00:00:00Z');
    const renew = async () => {
      if (path === 'reconcile') return void (await reconcile());
      await rtdn(g.t, `renew-${g.t}-${++n}`);
      await appleHook(a.id, `renew-${a.id}-${++n}`);
    };
    const newest = async () =>
      (await sql('select max(expires_at) as e from store_purchases where user_id = ?', [reviewer]))[0].e as string;
    reviewers.length = 0;
    await renew();
    expect(new Date(await newest()).getUTCFullYear()).toBeLessThan(2029);
    reviewers.push(reviewer);
    await renew();
    expect(new Date(await newest()).getUTCFullYear()).toBe(2029);
  });

  it('a webhook still records that a removed reviewer’s purchase ended', async () => {
    const g = googleTest(reviewer);
    await post(reviewer, 'google', g.body);
    reviewers.length = 0;
    h.play.subs.set(g.t, { ...googleFixture('expired', reviewer), testPurchase: {} });
    await rtdn(g.t, `end-${g.t}`);
    expect(await premium(reviewer)).toBe(false);
  });
});

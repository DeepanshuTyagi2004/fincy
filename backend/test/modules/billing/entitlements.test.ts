import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { ENTITLEMENT_TOKEN_TTL_SEC, verifyEntitlementToken } from '../../../src/modules/billing/entitlement-token.js';
import { billingEntitlements, createBillingEntitlements } from '../../../src/modules/billing/entitlements.js';
import { googleFixture, NOW, billingHarness, type BillingHarness } from '../../support/billing.js';
import { createDevice, createUser } from '../../support/users.js';

let h: BillingHarness;
const DAY = 86_400_000;
let n = 0;

beforeAll(async () => {
  h = await billingHarness();
});
afterAll(() => h.close());

const em = () => h.db.orm.em.fork();
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => em().execute(query, params);
const fresh = async () => (await createUser(em())).id;
const get = async (u: string, path: string) => request(h.app).get(path).set('Authorization', await h.bearer(u));
async function buy(u: string, fixture = 'active') {
  const t = `ent-token-${++n}`;
  h.play.subs.set(t, googleFixture(fixture, u));
  await request(h.app)
    .post('/v1/purchases/google')
    .set('Authorization', await h.bearer(u))
    .send({ productId: 'premium_monthly', purchaseToken: t });
  return t;
}

describe('GET /v1/entitlements', () => {
  it('requires a session', async () => {
    expect((await request(h.app).get('/v1/entitlements')).status).toBe(401);
  });

  it('is free with no rows', async () => {
    const u = await fresh();
    expect((await get(u, '/v1/entitlements')).body).toEqual({ premium: false, source: null, expiresAt: null, state: 'none' });
  });

  it('only shows the caller their own entitlement', async () => {
    const a = await fresh();
    const b = await fresh();
    await buy(a);
    expect((await get(a, '/v1/entitlements')).body.premium).toBe(true);
    expect((await get(b, '/v1/entitlements')).body.premium).toBe(false);
  });
});

describe('referral entitlement (EntitlementPort)', () => {
  it('grants 30 days, then extends from the end while running', async () => {
    const u = await fresh();
    expect(await billingEntitlements.isPremium(em(), u, NOW)).toBe(false);
    const port = createBillingEntitlements(() => NOW);
    await port.grantReferral(em(), u, 30);
    const first = await sql("select state, valid_until from entitlements where user_id = ? and source = 'referral'", [u]);
    expect(first[0].state).toBe('active');
    expect(new Date(first[0].valid_until).getTime()).toBe(NOW.getTime() + 30 * DAY);
    expect(await port.isPremium(em(), u, NOW)).toBe(true);
    expect(await port.isPremium(em(), u, new Date(NOW.getTime() + 31 * DAY))).toBe(false);

    await port.grantReferral(em(), u, 30);
    const second = await sql("select valid_until from entitlements where user_id = ? and source = 'referral'", [u]);
    expect(new Date(second[0].valid_until).getTime()).toBe(NOW.getTime() + 60 * DAY);
    expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [u]))[0].c).toBe(1);
    const events = await sql("select from_state, to_state, reason, actor from entitlement_events where user_id = ? order by created_at", [u]);
    expect(events).toEqual([
      { from_state: 'none', to_state: 'active', reason: 'referral_grant', actor: 'referral' },
      { from_state: 'active', to_state: 'active', reason: 'referral_grant', actor: 'referral' },
    ]);
  });

  it('restarts from now when the earlier grant has lapsed, and defaults to 30 days', async () => {
    const u = await fresh();
    await createBillingEntitlements(() => new Date(NOW.getTime() - 90 * DAY)).grantReferral(em(), u, 30);
    const port = createBillingEntitlements(() => NOW);
    await port.grantReferral(em(), u, undefined as unknown as number);
    const rows = await sql("select valid_until from entitlements where user_id = ? and source = 'referral'", [u]);
    expect(new Date(rows[0].valid_until).getTime()).toBe(NOW.getTime() + 30 * DAY);
  });

  it('shows in GET /entitlements as source referral; the longer entitlement wins when both exist', async () => {
    const u = await fresh();
    await createBillingEntitlements(() => NOW).grantReferral(em(), u, 10);
    const referral = (await get(u, '/v1/entitlements')).body;
    expect(referral).toMatchObject({ premium: true, source: 'referral', state: 'active' });
    expect(referral.expiresAt).toBe(new Date(NOW.getTime() + 10 * DAY).toISOString());
    await buy(u);
    const both = (await get(u, '/v1/entitlements')).body;
    expect(both).toMatchObject({ premium: true, source: 'store' });
    expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [u]))[0].c).toBe(2);
  });

  it('a lapsed referral is not premium and reports the last row', async () => {
    const u = await fresh();
    await createBillingEntitlements(() => new Date(NOW.getTime() - 90 * DAY)).grantReferral(em(), u, 30);
    expect((await get(u, '/v1/entitlements')).body).toMatchObject({ premium: false, source: 'referral' });
  });

  it('isPremium follows store state and time', async () => {
    const u = await fresh();
    await buy(u, 'on-hold');
    expect(await billingEntitlements.isPremium(em(), u, NOW)).toBe(false);
    const v = await fresh();
    await buy(v, 'canceled');
    expect(await billingEntitlements.isPremium(em(), v, NOW)).toBe(true);
    expect(await billingEntitlements.isPremium(em(), v, new Date('2027-01-01T00:00:00Z'))).toBe(false);
  });
});

/** A referral month waits while a paid plan runs, and starts when its access ends (#85). */
describe('a referral month beside a paid plan', () => {
  const PAID_END = Date.parse('2027-01-05T11:00:00.000Z');
  const NEXT_END = Date.parse('2027-02-05T11:00:00.000Z');
  const port = createBillingEntitlements(() => NOW);
  const referralEnd = async (u: string) =>
    new Date((await sql("select valid_until from entitlements where user_id = ? and source = 'referral'", [u]))[0].valid_until).getTime();
  /** The store's next answer for the same purchase. */
  async function reverify(u: string, t: string, fixture: string, expiryTime?: number) {
    const raw = googleFixture(fixture, u);
    if (expiryTime !== undefined) raw.lineItems![0]!.expiryTime = new Date(expiryTime).toISOString();
    h.play.subs.set(t, raw);
    const res = await request(h.app)
      .post('/v1/purchases/google')
      .set('Authorization', await h.bearer(u))
      .send({ productId: 'premium_monthly', purchaseToken: t });
    expect(res.status).toBe(200);
    return res.body;
  }

  it('earned while paying, it starts after the paid period and stacks there', async () => {
    const u = await fresh();
    await buy(u);
    await port.grantReferral(em(), u, 30);
    expect(await referralEnd(u)).toBe(PAID_END + 30 * DAY);
    await port.grantReferral(em(), u, 30);
    expect(await referralEnd(u)).toBe(PAID_END + 60 * DAY);
    expect((await get(u, '/v1/entitlements')).body).toMatchObject({
      premium: true,
      source: 'store',
      expiresAt: new Date(PAID_END).toISOString(),
    });
    expect(await port.isPremium(em(), u, new Date(PAID_END + 59 * DAY))).toBe(true);
  });

  it('running when a plan is bought, its unused time moves behind it, and behind each renewal once', async () => {
    const u = await fresh();
    await createBillingEntitlements(() => new Date(NOW.getTime() - 10 * DAY)).grantReferral(em(), u, 30);
    const t = await buy(u);
    expect(await referralEnd(u)).toBe(PAID_END + 20 * DAY);
    await reverify(u, t, 'active');
    expect(await referralEnd(u)).toBe(PAID_END + 20 * DAY);
    const renewed = await reverify(u, t, 'active', NEXT_END);
    expect(renewed).toMatchObject({ source: 'store', expiresAt: new Date(NEXT_END).toISOString() });
    expect(await referralEnd(u)).toBe(NEXT_END + 20 * DAY);
  });

  it('starts at once when the paid access ends early', async () => {
    const u = await fresh();
    const t = await buy(u);
    await port.grantReferral(em(), u, 30);
    const after = await reverify(u, t, 'on-hold');
    expect(after).toMatchObject({ premium: true, source: 'referral' });
    expect(await referralEnd(u)).toBe(NOW.getTime() + 30 * DAY);
  });

  // Rows saved before the month waited for the plan: it ends inside the paid period.
  it('that was running inside the paid period already is left as it is', async () => {
    const u = await fresh();
    const t = await buy(u);
    await port.grantReferral(em(), u, 30);
    const inside = new Date(PAID_END - 10 * DAY);
    await sql("update entitlements set valid_until = ? where user_id = ? and source = 'referral'", [inside, u]);
    await reverify(u, t, 'active', NEXT_END);
    expect(await referralEnd(u)).toBe(inside.getTime());
  });

  it('that is already over is not brought back by a purchase', async () => {
    const u = await fresh();
    await createBillingEntitlements(() => new Date(NOW.getTime() - 90 * DAY)).grantReferral(em(), u, 30);
    await buy(u);
    expect(await referralEnd(u)).toBe(NOW.getTime() - 60 * DAY);
  });
});

describe('purchases without an expiry', () => {
  it('give no access, on create and on update, and sort before dated entitlements', async () => {
    const u = await fresh();
    const t = `ent-token-${++n}`;
    const raw = googleFixture('active', u);
    delete (raw.lineItems ?? [])[0]!.expiryTime;
    h.play.subs.set(t, raw);
    const body = { productId: 'premium_monthly', purchaseToken: t };
    for (let i = 0; i < 2; i++) {
      const res = await request(h.app).post('/v1/purchases/google').set('Authorization', await h.bearer(u)).send(body);
      expect(res.body).toEqual({ premium: false, source: 'store', expiresAt: null, state: 'expired' });
    }
    await createBillingEntitlements(() => NOW).grantReferral(em(), u, 5);
    expect((await get(u, '/v1/entitlements')).body).toMatchObject({ premium: true, source: 'referral' });
    const second = `ent-token-${++n}`;
    const dated = googleFixture('active', u);
    h.play.subs.set(second, dated);
    await request(h.app).post('/v1/purchases/google').set('Authorization', await h.bearer(u)).send({ ...body, purchaseToken: second });
    expect((await get(u, '/v1/entitlements')).body).toMatchObject({ premium: true, source: 'store' });
  });
});

describe('several purchases or sources', () => {
  it('a user with two purchases gets the one that lasts longest; the longer source wins in the view', async () => {
    const u = await fresh();
    await buy(u, 'canceled');
    await buy(u, 'active');
    const view = (await get(u, '/v1/entitlements')).body;
    expect(view).toMatchObject({ premium: true, source: 'store', state: 'active', expiresAt: '2027-01-05T11:00:00.000Z' });
    const v = await fresh();
    await buy(v, 'canceled');
    await createBillingEntitlements(() => NOW).grantReferral(em(), v, 30);
    // The referral month is waiting behind the paid plan, so the plan is what shows.
    expect((await get(v, '/v1/entitlements')).body).toMatchObject({ source: 'store', state: 'canceled' });
  });
});

describe('the exported port', () => {
  it('billingEntitlements uses the real clock', async () => {
    const u = await fresh();
    await billingEntitlements.grantReferral(em(), u, 30);
    expect(await billingEntitlements.isPremium(em(), u, new Date())).toBe(true);
  });
});

describe('POST /v1/entitlements/token', () => {
  const post = async (u: string, body: unknown) =>
    request(h.app).post('/v1/entitlements/token').set('Authorization', await h.bearer(u)).send(body as object);

  it('requires a session and a strict body', async () => {
    expect((await request(h.app).post('/v1/entitlements/token').send({ deviceId: 'd' })).status).toBe(401);
    const u = await fresh();
    expect((await post(u, {})).status).toBe(400);
    expect((await post(u, { deviceId: 'd', premium: true })).status).toBe(400);
  });

  it('issues a 24 hour Ed25519 token for a premium user on their own device', async () => {
    const u = await fresh();
    const device = await createDevice(em(), u);
    await buy(u);
    const res = await post(u, { deviceId: device.deviceId });
    expect(res.status).toBe(200);
    expect(res.body.expiresAt).toBe(new Date(NOW.getTime() + ENTITLEMENT_TOKEN_TTL_SEC * 1000).toISOString());
    const claims = await verifyEntitlementToken(h.config, res.body.token, NOW);
    expect(claims).toMatchObject({ sub: u, dev: device.deviceId, premium: true, source: 'store' });
    expect(claims).not.toHaveProperty('deviceId');
  });

  it('expires with the entitlement: a short referral gives a short token', async () => {
    const u = await fresh();
    const device = await createDevice(em(), u);
    await createBillingEntitlements(() => NOW).grantReferral(em(), u, 1);
    const res = await post(u, { deviceId: device.deviceId });
    expect(res.status).toBe(200);
    expect(res.body.expiresAt).toBe(new Date(NOW.getTime() + DAY).toISOString());
    const sub = await fresh();
    const subDevice = await createDevice(em(), sub);
    await createBillingEntitlements(() => NOW).grantReferral(em(), sub, 0.05);
    const short = await post(sub, { deviceId: subDevice.deviceId });
    expect(short.body.expiresAt).toBe(new Date(NOW.getTime() + 0.05 * DAY).toISOString().replace(/\.\d+Z$/, '.000Z'));
  });

  it('refuses a device that is not the caller\'s, unknown, or revoked', async () => {
    const owner = await fresh();
    const other = await fresh();
    await buy(other);
    const device = await createDevice(em(), owner);
    expect((await post(other, { deviceId: device.deviceId })).body.error).toBe('device_unknown');
    expect((await post(other, { deviceId: 'no-such-device' })).status).toBe(403);
    const revoked = await createDevice(em(), other, { revokedAt: new Date() });
    expect((await post(other, { deviceId: revoked.deviceId })).status).toBe(403);
  });

  it('refuses a user without premium', async () => {
    const u = await fresh();
    const device = await createDevice(em(), u);
    const res = await post(u, { deviceId: device.deviceId });
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('not_premium');
  });

  it('fails closed (500) when the signing key is not configured', async () => {
    const bare = await billingHarness({ ENTITLEMENT_PRIVATE_KEY: undefined });
    try {
      const u = (await createUser(bare.db.orm.em.fork())).id;
      const device = await createDevice(bare.db.orm.em.fork(), u);
      await createBillingEntitlements(() => NOW).grantReferral(bare.db.orm.em.fork(), u, 30);
      const res = await request(bare.app)
        .post('/v1/entitlements/token')
        .set('Authorization', await bare.bearer(u))
        .send({ deviceId: device.deviceId });
      // The referral row is valid at real time too, so the only failure left is the key.
      expect(res.status).toBe(500);
    } finally {
      await bare.close();
    }
  });
});

describe('entitlement_events', () => {
  it('is append-only: update and delete are rejected by the database', async () => {
    const u = await fresh();
    await buy(u);
    await expect(sql('update entitlement_events set reason = ? where user_id = ?', ['x', u])).rejects.toThrow(/append-only/);
    await expect(sql('delete from entitlement_events where user_id = ?', [u])).rejects.toThrow(/append-only/);
    expect((await sql('select count(*)::int as c from entitlement_events where user_id = ?', [u]))[0].c).toBe(1);
  });

  it('survives deleting the user (no foreign key), the purchase rows do not', async () => {
    const u = await fresh();
    await buy(u);
    await sql('delete from users where id = ?', [u]);
    expect((await sql('select count(*)::int as c from entitlement_events where user_id = ?', [u]))[0].c).toBe(1);
    expect((await sql('select count(*)::int as c from store_purchases where user_id = ?', [u]))[0].c).toBe(0);
    expect((await sql('select count(*)::int as c from entitlements where user_id = ?', [u]))[0].c).toBe(0);
  });
});

import { PgBoss } from 'pg-boss';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { createApp } from '../../../src/app.js';
import { startJobs } from '../../../src/jobs/boss.js';
import { createBillingEntitlements, expireLapsed, lockUser } from '../../../src/modules/billing/entitlements.js';
import { RECONCILE_CRON, RECONCILE_QUEUE, registerBillingJobs } from '../../../src/modules/billing/jobs.js';
import { createBillingService } from '../../../src/modules/billing/service.js';
import { StoreError } from '../../../src/modules/billing/store.js';
import { appleFixture, billingHarness, googleFixture, NOW, type BillingHarness } from '../../support/billing.js';
import { testDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let h: BillingHarness;
let n = 0;
const DAY = 86_400_000;

beforeAll(async () => {
  h = await billingHarness();
});
afterAll(() => h.close());

const em = () => h.db.orm.em.fork();
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => em().execute(query, params);
const fresh = async () => (await createUser(em())).id;
const service = (now = NOW) =>
  createBillingService({ config: h.config, verifiers: { play: h.play, apple: h.apple }, now: () => now });
async function buy(u: string, fixture = 'active') {
  const t = `rec-token-${++n}`;
  h.play.subs.set(t, googleFixture(fixture, u));
  const res = await request(h.app)
    .post('/v1/purchases/google')
    .set('Authorization', await h.bearer(u))
    .send({ productId: 'premium_monthly', purchaseToken: t });
  expect(res.status).toBe(200);
  return t;
}
const state = async (u: string) => (await sql("select state from entitlements where user_id = ? and source = 'store'", [u]))[0]?.state;

describe('reconcile', () => {
  it('re-verifies live purchases, counts store failures, and leaves ended ones alone', async () => {
    // Earlier tests of this file may have left live purchases; take a baseline.
    const base = await service().reconcile(em());
    const changed = await fresh();
    const failing = await fresh();
    const ended = await fresh();
    const tChanged = await buy(changed);
    const tFailing = await buy(failing);
    await buy(ended, 'expired');
    h.play.subs.set(tChanged, googleFixture('on-hold', changed));
    h.play.failures.set(tFailing, new StoreError('unavailable'));
    const result = await service().reconcile(em());
    expect(result).toMatchObject({ checked: base.checked + 2, failed: 1 });
    expect(await state(changed)).toBe('on_hold');
    expect(await state(failing)).toBe('active');
    const events = await sql("select actor, reason from entitlement_events where user_id = ? and to_state = 'on_hold'", [changed]);
    expect(events).toEqual([{ actor: 'reconcile', reason: 'reconcile' }]);
    h.play.failures.delete(tFailing);
  });

  it('checks every purchase, a page at a time', async () => {
    const all = (await service().reconcile(em())).checked;
    expect(all).toBeGreaterThan(1);
    const owners = [await fresh(), await fresh(), await fresh()];
    for (const u of owners) h.play.subs.set(await buy(u), googleFixture('on-hold', u));
    // Each page starts after the last id, so a row whose state changed is neither skipped nor read twice.
    expect((await service().reconcile(em(), 2)).checked).toBe(all + 3);
    for (const u of owners) expect(await state(u)).toBe('on_hold');
  });

  it('re-verifies Apple purchases too', async () => {
    const u = await fresh();
    const f = appleFixture('active', u);
    f.transaction.originalTransactionId = `apple-rec-${u}`;
    h.apple.add(`jws-rec-${u}`, f);
    await request(h.app).post('/v1/purchases/apple').set('Authorization', await h.bearer(u)).send({ signedTransactionInfo: `jws-rec-${u}` });
    f.transaction.revocationDate = 1796600000000;
    await service().reconcile(em());
    expect(await state(u)).toBe('revoked');
  });

  it('retries a failed acknowledgement', async () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    const u = await fresh();
    h.play.ackFails = true;
    const t = await buy(u);
    h.play.ackFails = false;
    expect((await sql('select acknowledged_at from store_purchases where store_purchase_id = ?', [t]))[0].acknowledged_at).toBeNull();
    // Reconcile re-reads the store (still PENDING ack) and then retries the acknowledgement.
    const result = await service().reconcile(em());
    expect(result.acknowledged).toBeGreaterThanOrEqual(1);
    expect(h.play.acked).toContain(t);
    expect((await sql('select acknowledged_at from store_purchases where store_purchase_id = ?', [t]))[0].acknowledged_at).not.toBeNull();
    warn.mockRestore();
  });

  it('does not acknowledge a purchase that no longer grants access', async () => {
    const u = await fresh();
    const t = `rec-token-${++n}`;
    h.play.subs.set(t, googleFixture('active', u));
    h.play.ackFails = true;
    vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    await request(h.app).post('/v1/purchases/google').set('Authorization', await h.bearer(u)).send({ productId: 'premium_monthly', purchaseToken: t });
    h.play.ackFails = false;
    h.play.subs.set(t, { ...googleFixture('expired', u), acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING' });
    const before = h.play.acked.length;
    await service().reconcile(em());
    expect(h.play.acked.length).toBe(before);
    expect(await state(u)).toBe('expired');
  });

  it('expires lapsed entitlements, store and referral, with an event each', async () => {
    const u = await fresh();
    await buy(u, 'canceled');
    const r = await fresh();
    await createBillingEntitlements(() => NOW).grantReferral(em(), r, 30);
    // 60 days later: the store has nothing newer, the referral ran out.
    const later = new Date(NOW.getTime() + 60 * DAY);
    h.play.subs.forEach((raw, t) => {
      if (raw.externalAccountIdentifiers?.obfuscatedExternalAccountId === u) h.play.subs.set(t, googleFixture('expired', u));
    });
    const result = await service(later).reconcile(em());
    expect(result.expired).toBeGreaterThanOrEqual(1);
    expect(await state(u)).toBe('expired');
    const [referral] = await sql("select state from entitlements where user_id = ? and source = 'referral'", [r]);
    expect(referral.state).toBe('expired');
    const events = await sql("select from_state, to_state, reason, actor from entitlement_events where user_id = ? and reason = 'lapsed'", [r]);
    expect(events).toEqual([{ from_state: 'active', to_state: 'expired', reason: 'lapsed', actor: 'reconcile' }]);
  });
});

describe('expiring lapsed entitlements', () => {
  it('waits for a concurrent renewal and does not overwrite it', async () => {
    const u = await fresh();
    await createBillingEntitlements(() => NOW).grantReferral(em(), u, 1);
    const later = new Date(NOW.getTime() + 2 * DAY);
    const renewedUntil = new Date(later.getTime() + 7 * DAY);
    let expiring: Promise<number> | undefined;
    await em().transactional(async (renewing) => {
      await lockUser(renewing, u);
      // The expiry job starts now: it sees the lapsed row, then blocks on our lock.
      expiring = em().transactional((tem) => expireLapsed(tem, later, 'reconcile'));
      await new Promise((resolve) => setTimeout(resolve, 300));
      await renewing.execute("update entitlements set valid_until = ? where user_id = ? and source = 'referral'", [renewedUntil, u]);
    });
    expect(await expiring).toBe(0);
    const [row] = await sql("select state, valid_until from entitlements where user_id = ? and source = 'referral'", [u]);
    expect(row.state).toBe('active');
    expect(new Date(row.valid_until).getTime()).toBe(renewedUntil.getTime());
    expect((await sql("select count(*)::int as c from entitlement_events where user_id = ? and reason = 'lapsed'", [u]))[0].c).toBe(0);
  });
});

describe('notification retention', () => {
  it('erases raw payloads after 30 days and keeps the rest of the row', async () => {
    const u = await fresh();
    const t = await buy(u);
    const data = Buffer.from(JSON.stringify({ packageName: 'app.fincy', subscriptionNotification: { purchaseToken: t } })).toString('base64');
    const id = `retention-${++n}`;
    const res = await request(h.app)
      .post('/v1/webhooks/google-rtdn')
      .set('Authorization', 'Bearer push-token')
      .send({ message: { messageId: id, data } });
    expect(res.status).toBe(204);
    const row = async () => (await sql('select signed_payload, notification_type, outcome, processed_at, received_at from store_notifications where message_id = ?', [id]))[0];
    expect((await row()).signed_payload).toBe(data);

    const soon = new Date(Date.now() + 29 * DAY);
    expect((await service(soon).reconcile(em())).purged).toBe(0);
    expect((await row()).signed_payload).toBe(data);

    const after = new Date(Date.now() + 31 * DAY);
    expect((await service(after).reconcile(em())).purged).toBeGreaterThanOrEqual(1);
    expect(await row()).toMatchObject({ signed_payload: null, notification_type: 'subscription', outcome: 'applied' });
    expect((await row()).processed_at).not.toBeNull();
    expect((await service(after).reconcile(em())).purged).toBe(0);
  });
});

describe('billing job', () => {
  it('schedules daily and runs the reconcile handler through pg-boss', async () => {
    const db = await testDb();
    const boss: PgBoss = await startJobs(db.config);
    const info = vi.spyOn(console, 'info').mockImplementation(() => undefined);
    try {
      const ran = new Promise<void>((resolve) => {
        const reconcile = vi.fn(async () => {
          resolve();
          return { checked: 3, failed: 0, acknowledged: 0, expired: 1, purged: 0 };
        });
        void registerBillingJobs(boss, db.orm, reconcile).then(() => boss.send(RECONCILE_QUEUE, {}));
      });
      await ran;
      await vi.waitFor(() => expect(info).toHaveBeenCalledWith('billing_reconcile', { checked: 3, failed: 0, acknowledged: 0, expired: 1, purged: 0 }));
      const schedules = await boss.getSchedules();
      expect(schedules.map((s) => [s.name, s.cron])).toContainEqual([RECONCILE_QUEUE, RECONCILE_CRON]);
      // pg-boss's default is 15 minutes: a longer run would be started again beside itself.
      expect(schedules.find((s) => s.name === RECONCILE_QUEUE)?.options).toMatchObject({ expireInSeconds: 6 * 3600 });
    } finally {
      info.mockRestore();
      await boss.stop({ graceful: false });
      await db.close();
    }
  });
});

describe('default wiring', () => {
  it('without store credentials the real clients fail closed (503), never grant', async () => {
    const db = await testDb();
    const app = createApp({ orm: db.orm, config: db.config });
    try {
      const u = (await createUser(db.orm.em.fork())).id;
      const { signAccessToken } = await import('../../../src/http/access-token.js');
      const auth = `Bearer ${await signAccessToken(db.config, u)}`;
      const g = await request(app).post('/v1/purchases/google').set('Authorization', auth).send({ productId: 'premium_monthly', purchaseToken: 't' });
      expect(g.status).toBe(503);
      const a = await request(app).post('/v1/purchases/apple').set('Authorization', auth).send({ signedTransactionInfo: 'x' });
      expect(a.status).toBe(503);
      expect((await request(app).get('/v1/entitlements').set('Authorization', auth)).body.premium).toBe(false);
      expect((await request(app).post('/v1/webhooks/google-rtdn').send({})).status).toBe(401);
    } finally {
      await app.locals.close();
      await db.close();
    }
  });
});

describe('default clock', () => {
  it('reconcile runs with the system clock when none is injected', async () => {
    const svc = createBillingService({ config: h.config, verifiers: { play: h.play, apple: h.apple } });
    expect(await svc.reconcile(em())).toMatchObject({ failed: expect.any(Number) });
  });
});

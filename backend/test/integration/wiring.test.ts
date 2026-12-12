import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { createBillingEntitlements } from '../../src/modules/billing/entitlements.js';
import { referralOnNewUser } from '../../src/modules/wiring.js';
import { createUser } from '../support/users.js';
import { fakeDeps, fbToken } from '../modules/auth/fakes.js';
import { testApp, type TestApp } from '../support/app.js';

let t: TestApp;
let n = 0;
beforeAll(async () => {
  t = await testApp({ auth: fakeDeps() });
});
afterAll(() => t.close());

const em = () => t.db.orm.em.fork();
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => em().execute(query, params);

/** Seeds a shared group directly (the API only adds people you are already connected to). */
async function link(...ids: string[]) {
  const [gid] = (await sql("insert into groups (id, created_at, updated_at, name, created_by_id) values (gen_random_uuid(), now(), now(), 'Link', ?) returning id", [ids[0]])).map((r) => r.id);
  for (const id of ids) await sql('insert into group_members (id, created_at, updated_at, group_id, user_id) values (gen_random_uuid(), now(), now(), ?, ?)', [gid, id]);
}

async function signUp(name: string, referralCode?: string, optIn = false) {
  const uid = `wire-${++n}`;
  const phoneNumber = `+9166${String(n).padStart(8, '0')}`;
  const body = { idToken: fbToken({ uid, phoneNumber }), deviceId: `wdev-${n}`, devicePlatform: 'android', ...(referralCode ? { referralCode } : {}) };
  const res = await request(t.app).post('/v1/auth/firebase').send(body);
  expect(res.status).toBe(200);
  const id = res.body.user.id as string;
  await sql('update users set name = ?, registry_opt_in = ? where id = ?', [name, optIn, id]);
  return { id, uid, phoneNumber, auth: { Authorization: `Bearer ${res.body.accessToken}` } };
}

describe('splits premium check', () => {
  const split = (me: string, other: string) => ({
    paise: 1000,
    payerUserId: me,
    shares: [{ userId: me, paise: 500 }, { userId: other, paise: 500 }],
  });

  it('Free user gets 402 on the 6th split, Premium user can save it', async () => {
    const a = await signUp('Free');
    const p = await signUp('Prem');
    const b = await signUp('Other');
    await link(a.id, b.id);
    await link(p.id, b.id);
    await createBillingEntitlements().grantReferral(em(), p.id, 30);
    for (const u of [a, p]) {
      // Tickets: splits 4-5 need an old ticket, so seed the counter directly.
      await sql(
        "insert into split_counters (id, created_at, updated_at, user_id, day, count) values (gen_random_uuid(), now(), now(), ?, to_char(now() at time zone 'Asia/Kolkata', 'YYYY-MM-DD'), 5)",
        [u.id],
      );
    }
    const free = await request(t.app).post('/v1/splits').set(a.auth).send(split(a.id, b.id));
    expect(free.status).toBe(402);
    const prem = await request(t.app).post('/v1/splits').set(p.auth).send(split(p.id, b.id));
    expect(prem.status).toBe(201);
  });
});

describe('referral on sign-up', () => {
  it('redeems a valid code: both get a 30-day referral entitlement, referrer sees joined 1', async () => {
    const a = await signUp('Referrer');
    const code = (await request(t.app).get('/v1/referrals/me').set(a.auth)).body.code as string;
    expect((await request(t.app).get('/v1/referrals/me').set(a.auth)).body.joined).toBe(0);
    const b = await signUp('Joiner', code);
    for (const u of [a, b]) {
      const res = await request(t.app).get('/v1/entitlements').set(u.auth);
      expect(res.body).toMatchObject({ premium: true, source: 'referral', state: 'active' });
      const days = (new Date(res.body.expiresAt).getTime() - Date.now()) / 86_400_000;
      expect(days).toBeGreaterThan(29.9);
      expect(days).toBeLessThanOrEqual(30);
    }
    expect((await request(t.app).get('/v1/referrals/me').set(a.auth)).body.joined).toBe(1);
  });

  it('an invalid code does not fail sign-up and logs a code-only event', async () => {
    const info = vi.spyOn(console, 'info').mockImplementation(() => {});
    const b = await signUp('Nobody', 'NOSUCH1');
    expect((await request(t.app).get('/v1/entitlements').set(b.auth)).body.premium).toBe(false);
    expect(info).toHaveBeenCalledWith('referral_redeem', { result: 'invalid_code' });
    info.mockRestore();
  });

  it('no code: nothing is logged or redeemed', async () => {
    const info = vi.spyOn(console, 'info').mockImplementation(() => {});
    await signUp('Plain');
    expect(info).not.toHaveBeenCalledWith('referral_redeem', expect.anything());
    info.mockRestore();
  });
});

describe('account deletion', () => {
  it('purges votes, memberships, counters, tickets, referral rows; keeps others consistent', async () => {
    const del = await signUp('Leaver', undefined, true);
    const pal = await signUp('Pal', undefined, true);
    const refd = await signUp('Referred');
    // votes: 4 other voters + deleted user on one upi hash -> k = 5
    const hash = 'b'.repeat(64);
    const others = [pal, ...(await Promise.all([1, 2, 3].map(() => signUp('V', undefined, true))))];
    for (const u of [del, ...others]) {
      expect((await request(t.app).post('/v1/registry/votes').set(u.auth).send({ upiHash: hash, category: 'food' })).status).toBe(204);
    }
    expect((await request(t.app).get(`/v1/registry/${hash}`).set(pal.auth)).body.total).toBe(5);

    // group + split where Leaver paid and Pal owes; a settlement; counters and ticket; referral
    await link(del.id, pal.id);
    const group = await request(t.app).post('/v1/groups').set(del.auth).send({ name: 'Trip', memberUserIds: [pal.id] });
    expect(group.status).toBe(201);
    await sql('insert into group_members (id, created_at, updated_at, group_id, user_id) values (gen_random_uuid(), now(), now(), ?, ?)', [group.body.id, pal.id]);
    const sp = await request(t.app).post('/v1/splits').set(del.auth).send({
      groupId: group.body.id,
      paise: 1000,
      note: 'private note',
      payerUserId: del.id,
      shares: [{ userId: del.id, paise: 400 }, { userId: pal.id, paise: 600 }],
    });
    expect(sp.status).toBe(201);
    await sql(
      "insert into split_tickets (id, created_at, updated_at, user_id, day, issued_at) values (gen_random_uuid(), now(), now(), ?, '2026-01-01', now())",
      [del.id],
    );
    await sql('update users set referral_code = ? where id = ?', ['LEAVE7', del.id]);
    await sql(
      'insert into referral_redemptions (id, created_at, updated_at, new_user_id, referrer_id) values (gen_random_uuid(), now(), now(), ?, ?)',
      [refd.id, del.id],
    );
    await sql(
      'insert into referral_redemptions (id, created_at, updated_at, new_user_id, referrer_id) values (gen_random_uuid(), now(), now(), ?, ?)',
      [del.id, pal.id],
    );
    const bal = (await request(t.app).get('/v1/balances').set(pal.auth)).body;
    expect(JSON.stringify(bal)).toContain('-600');

    const res = await request(t.app).delete('/v1/me').set(del.auth).send({ recentIdToken: fbToken({ uid: del.uid, phoneNumber: del.phoneNumber, authAgeSec: 30 }) });
    expect(res.status).toBe(204);

    expect(await sql('select 1 from registry_votes where user_id = ?', [del.id])).toHaveLength(0);
    expect((await request(t.app).get(`/v1/registry/${hash}`).set(pal.auth)).body).toEqual({ total: 0 });
    for (const table of ['group_members', 'split_counters', 'split_tickets', 'entitlements']) {
      expect(await sql(`select 1 from ${table} where user_id = ?`, [del.id])).toHaveLength(0);
    }
    expect(await sql('select 1 from referral_redemptions where referrer_id = ?', [del.id])).toHaveLength(0);
    expect((await sql('select referral_code from users where id = ?', [del.id]))[0].referral_code).toBeNull();
    // Split history of others stays; personal text is scrubbed; Pal still owes the (anonymised) payer.
    expect((await sql('select note from splits where id = ?', [sp.body.id]))[0].note).toBeNull();
    expect(await sql('select 1 from split_shares where user_id = ?', [pal.id])).toHaveLength(1);
    const after = (await request(t.app).get('/v1/balances').set(pal.auth)).body;
    expect(JSON.stringify(after)).toContain('-600');
    expect(JSON.stringify(after)).not.toContain('Leaver');
    // Where the leaver was referred, the row stays: it only carries ids and keeps the referrer's count consistent.
    expect(await sql('select 1 from referral_redemptions where new_user_id = ?', [del.id])).toHaveLength(1);
    expect(await sql('select 1 from referral_redemptions where new_user_id = ?', [refd.id])).toHaveLength(0);
  });

  it('deletes a group once its last member is gone; store purchases are scrubbed but kept; audit stays', async () => {
    const solo = await signUp('Solo');
    const group = await request(t.app).post('/v1/groups').set(solo.auth).send({ name: 'Mine', memberUserIds: [] });
    await createBillingEntitlements().grantReferral(em(), solo.id, 30);
    await sql(
      `insert into store_purchases (id, created_at, updated_at, user_id, platform, store_purchase_id, product_id, account_link, state, environment, raw_last_verified)
       values (gen_random_uuid(), now(), now(), ?, 'google', ?, 'premium_monthly', ?, 'active', 'production', '{"a":1}')`,
      [solo.id, `tok-${solo.id}`, solo.id],
    );
    const res = await request(t.app).delete('/v1/me').set(solo.auth).send({ recentIdToken: fbToken({ uid: solo.uid, phoneNumber: solo.phoneNumber, authAgeSec: 30 }) });
    expect(res.status).toBe(204);
    expect(await sql('select 1 from groups where id = ?', [group.body.id])).toHaveLength(0);
    const [purchase] = await sql('select account_link, raw_last_verified from store_purchases where user_id = ?', [solo.id]);
    expect(purchase).toEqual({ account_link: null, raw_last_verified: null });
    expect((await sql('select 1 from entitlement_events where user_id = ?', [solo.id])).length).toBeGreaterThan(0);
    expect(await sql("select 1 from entitlements where user_id = ? and source = 'referral'", [solo.id])).toHaveLength(0);
  });
});

describe('hooks overridden through V1Deps', () => {
  it('a test can drop the cleanup hook (undefined override wins over the default)', async () => {
    const bare = await testApp({ auth: fakeDeps({ onAccountDeleted: undefined, onNewUser: undefined } as never) });
    try {
      const uid = 'bare-1';
      const phoneNumber = '+919655500001';
      const si = await request(bare.app)
        .post('/v1/auth/firebase')
        .send({ idToken: fbToken({ uid, phoneNumber }), deviceId: 'bare-dev', devicePlatform: 'android', referralCode: 'ANYCODE' });
      expect(si.status).toBe(200);
      const del = await request(bare.app)
        .delete('/v1/me')
        .set('Authorization', `Bearer ${si.body.accessToken}`)
        .send({ recentIdToken: fbToken({ uid, phoneNumber, authAgeSec: 30 }) });
      expect(del.status).toBe(204);
    } finally {
      await bare.close();
    }
  });
});

describe('referral failure and device erasure', () => {
  it('a throwing entitlement port does not fail sign-up and leaves no grant', async () => {
    const info = vi.spyOn(console, 'info').mockImplementation(() => {});
    const a = await signUp('Inviter');
    const code = (await request(t.app).get('/v1/referrals/me').set(a.auth)).body.code as string;
    const failing = { isPremium: async () => false, grantReferral: async () => { throw new Error('boom'); } };
    const b = await createUser(em());
    await referralOnNewUser(t.db.config, failing)(em(), b.id, code, { phone: '+910000000001' });
    expect(info).toHaveBeenCalledWith('referral_redeem', { result: 'error' });
    expect(await sql('select 1 from referral_redemptions where new_user_id = ?', [b.id])).toHaveLength(0);
    expect(await sql('select 1 from entitlements where user_id in (?, ?)', [a.id, b.id])).toHaveLength(0);
    info.mockRestore();
  });

  it('deletion erases devices, refresh tokens and security events', async () => {
    const u = await signUp('Devices');
    await sql("insert into security_events (id, created_at, updated_at, user_id, kind, device_id) values (gen_random_uuid(), now(), now(), ?, 'new_device_sign_in', 'x')", [u.id]);
    expect((await sql('select 1 from devices where user_id = ?', [u.id])).length).toBeGreaterThan(0);
    const res = await request(t.app).delete('/v1/me').set(u.auth).send({ recentIdToken: fbToken({ uid: u.uid, phoneNumber: u.phoneNumber, authAgeSec: 30 }) });
    expect(res.status).toBe(204);
    for (const table of ['devices', 'refresh_tokens', 'security_events']) {
      expect(await sql(`select 1 from ${table} where user_id = ?`, [u.id])).toHaveLength(0);
    }
  });
});

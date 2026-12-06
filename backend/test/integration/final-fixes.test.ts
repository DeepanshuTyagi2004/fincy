import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { cancelPlayRenewals } from '../../src/modules/billing/account-deletion.js';
import { FakeApple, FakePlay } from '../support/billing.js';
import { deletedUids, fakeDeps, fbToken } from '../modules/auth/fakes.js';
import { testApp, type TestApp } from '../support/app.js';

const play = new FakePlay();
let t: TestApp;
let n = 0;
beforeAll(async () => {
  t = await testApp({
    auth: fakeDeps(),
    billing: { verifiers: { play, apple: new FakeApple(), oidc: async () => ({ email: null, emailVerified: false }) } },
  });
});
afterAll(() => t.close());

const em = () => t.db.orm.em.fork();
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => em().execute(query, params);

interface Identity {
  uid: string;
  phoneNumber?: string;
}

async function signIn(identity: Identity, referralCode?: string) {
  const body = { idToken: fbToken(identity), deviceId: `fdev-${++n}`, devicePlatform: 'android', ...(referralCode ? { referralCode } : {}) };
  const res = await request(t.app).post('/v1/auth/firebase').send(body);
  expect(res.status).toBe(200);
  return { id: res.body.user.id as string, auth: { Authorization: `Bearer ${res.body.accessToken}` } };
}

const newPhone = () => `+9177${String(++n).padStart(8, '0')}`;
const remove = (auth: Record<string, string>, identity: Identity) =>
  request(t.app).delete('/v1/me').set(auth).send({ recentIdToken: fbToken({ ...identity, authAgeSec: 30 }) });
const grantRows = async (userId: string) => sql("select 1 from entitlements where user_id = ? and source = 'referral'", [userId]);

describe('referral cannot be redeemed again after delete and re-sign-up (I1)', () => {
  it('same phone number: second redemption is already_redeemed, no new grant, joined stays 1', async () => {
    const info = vi.spyOn(console, 'info').mockImplementation(() => {});
    const referrer = { uid: `r-${++n}`, phoneNumber: newPhone() };
    const a = await signIn(referrer);
    const code = (await request(t.app).get('/v1/referrals/me').set(a.auth)).body.code as string;

    const friend = { uid: `f-${++n}`, phoneNumber: newPhone() };
    const first = await signIn(friend, code);
    expect(info).toHaveBeenCalledWith('referral_redeem', { result: 'redeemed' });
    await remove(first.auth, friend).then((r) => expect(r.status).toBe(204));

    // Same number, a fresh Firebase uid, a brand-new account.
    const second = await signIn({ uid: `f2-${++n}`, phoneNumber: friend.phoneNumber }, code);
    expect(second.id).not.toBe(first.id);
    expect(info).toHaveBeenLastCalledWith('referral_redeem', { result: 'already_redeemed' });
    expect(await grantRows(second.id)).toHaveLength(0);
    expect((await request(t.app).get('/v1/referrals/me').set(a.auth)).body.joined).toBe(1);
    const stored = await sql('select referee_hash from referral_redemptions where referrer_id = ?', [a.id]);
    expect(stored).toHaveLength(1);
    expect(stored[0].referee_hash).toMatch(/^[0-9a-f]{64}$/);
    expect(JSON.stringify(stored)).not.toContain(friend.phoneNumber);
    info.mockRestore();
  });

  it('phone-less (Google/Apple) sign-up is keyed on the Firebase uid', async () => {
    const info = vi.spyOn(console, 'info').mockImplementation(() => {});
    const a = await signIn({ uid: `r-${++n}`, phoneNumber: newPhone() });
    const code = (await request(t.app).get('/v1/referrals/me').set(a.auth)).body.code as string;
    const google = { uid: `g-${++n}` };
    const first = await signIn(google, code);
    expect(info).toHaveBeenCalledWith('referral_redeem', { result: 'redeemed' });
    await remove(first.auth, google).then((r) => expect(r.status).toBe(204));
    const second = await signIn(google, code);
    expect(info).toHaveBeenLastCalledWith('referral_redeem', { result: 'already_redeemed' });
    expect(await grantRows(second.id)).toHaveLength(0);
    info.mockRestore();
  });
});

describe('account delete also removes the step-up Firebase user (I2)', () => {
  it('a Truecaller-only account: the re-verify uid is deleted, nothing logged with it', async () => {
    deletedUids.length = 0;
    const phoneNumber = newPhone();
    const res = await request(t.app)
      .post('/v1/auth/truecaller')
      .send({ authorizationCode: `tc:${phoneNumber}`, codeVerifier: 'v'.repeat(43), deviceId: `tdev-${++n}`, devicePlatform: 'android' });
    expect(res.status).toBe(200);
    const auth = { Authorization: `Bearer ${res.body.accessToken}` };
    const done = await remove(auth, { uid: 'reverify-uid', phoneNumber });
    expect(done.status).toBe(204);
    expect(deletedUids).toEqual(['reverify-uid']);
  });

  it('stored uid and a different step-up uid are both deleted; a failure of one does not stop the other', async () => {
    deletedUids.length = 0;
    const error = vi.spyOn(console, 'error').mockImplementation(() => {});
    const phoneNumber = newPhone();
    const stored = { uid: `fail-stored-${++n}`, phoneNumber };
    const u = await signIn(stored);
    const done = await remove(u.auth, { uid: `step-${n}`, phoneNumber });
    expect(done.status).toBe(204);
    expect(deletedUids).toEqual([`step-${n}`]);
    expect(error).toHaveBeenCalledWith('firebase_delete_failed', expect.objectContaining({ correlationId: expect.any(String) }));
    expect(JSON.stringify(error.mock.calls)).not.toContain(phoneNumber);
    error.mockRestore();
  });

  it('the same uid is deleted once', async () => {
    deletedUids.length = 0;
    const id = { uid: `same-${++n}`, phoneNumber: newPhone() };
    const u = await signIn(id);
    expect((await remove(u.auth, id)).status).toBe(204);
    expect(deletedUids).toEqual([id.uid]);
  });
});

async function addPurchase(userId: string, token: string, platform: 'google' | 'apple', state: string) {
  await sql(
    `insert into store_purchases (id, created_at, updated_at, user_id, platform, store_purchase_id, product_id, account_link, state, environment)
     values (gen_random_uuid(), now(), now(), ?, ?, ?, 'premium_monthly', ?, ?, 'production')`,
    [userId, platform, token, userId, state],
  );
}

describe('account delete cancels Google Play renewals (I4)', () => {
  it('cancels only renewing Google purchases; purchases stay owned by the deleted user', async () => {
    play.cancelled.length = 0;
    const id = { uid: `p-${++n}`, phoneNumber: newPhone() };
    const u = await signIn(id);
    const tag = `pc-${n}`;
    await addPurchase(u.id, `${tag}-active`, 'google', 'active');
    await addPurchase(u.id, `${tag}-grace`, 'google', 'grace');
    await addPurchase(u.id, `${tag}-expired`, 'google', 'expired');
    await addPurchase(u.id, `${tag}-canceled`, 'google', 'canceled');
    await addPurchase(u.id, `${tag}-apple`, 'apple', 'active');
    expect((await remove(u.auth, id)).status).toBe(204);
    expect(play.cancelled.sort()).toEqual([`${tag}-active`, `${tag}-grace`]);
    const kept = await sql('select user_id from store_purchases where store_purchase_id like ?', [`${tag}-%`]);
    expect(kept).toHaveLength(5);
    expect(kept.every((r) => r.user_id === u.id)).toBe(true);
  });

  it('a Play failure is logged as a code word and does not fail the delete', async () => {
    const error = vi.spyOn(console, 'error').mockImplementation(() => {});
    play.cancelFails = true;
    const id = { uid: `p-${++n}`, phoneNumber: newPhone() };
    const u = await signIn(id);
    await addPurchase(u.id, `pf-${n}`, 'google', 'active');
    expect((await remove(u.auth, id)).status).toBe(204);
    play.cancelFails = false;
    expect(error).toHaveBeenCalledWith('play_cancel_failed', { platform: 'google' });
    expect(JSON.stringify(error.mock.calls)).not.toContain(`pf-${n}`);
    error.mockRestore();
  });

  it('a failing after-delete hook is logged and does not fail the delete', async () => {
    const error = vi.spyOn(console, 'error').mockImplementation(() => {});
    const bare = await testApp({
      auth: fakeDeps({
        afterAccountDeleted: async () => {
          throw new Error('boom');
        },
      }),
    });
    try {
      const id = { uid: `h-${++n}`, phoneNumber: newPhone() };
      const body = { idToken: fbToken(id), deviceId: `hdev-${n}`, devicePlatform: 'android' };
      const s = (await request(bare.app).post('/v1/auth/firebase').send(body)).body;
      const res = await request(bare.app)
        .delete('/v1/me')
        .set({ Authorization: `Bearer ${s.accessToken}` })
        .send({ recentIdToken: fbToken({ ...id, authAgeSec: 30 }) });
      expect(res.status).toBe(204);
      expect(error).toHaveBeenCalledWith('after_delete_failed', expect.objectContaining({ correlationId: expect.any(String) }));
    } finally {
      await bare.close();
      error.mockRestore();
    }
  });

  it('cancelPlayRenewals with no purchases does nothing', async () => {
    const u = await signIn({ uid: `e-${++n}`, phoneNumber: newPhone() });
    play.cancelled.length = 0;
    await cancelPlayRenewals(play, em(), u.id);
    expect(play.cancelled).toEqual([]);
  });
});


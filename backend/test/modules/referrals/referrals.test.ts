import { randomBytes } from 'node:crypto';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { ensureReferralCode, generateCode, redeemReferral, referralStats, refereeHash, refereeHashes } from '../../../src/modules/referrals/referrals.service.js';
import type { VerifiedIdentity } from '../../../src/modules/auth/auth.service.js';
import { referralOnNewUser } from '../../../src/modules/wiring.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
let app: ReturnType<typeof createApp>;
const grants: [string, number][] = [];
const entitlements: EntitlementPort = {
  ...noPremium,
  grantReferral: async (_em, id, days) => {
    grants.push([id, days]);
  },
};
const CODE = /^[A-HJ-NP-Z2-9]{6}$/;
const em = () => db.orm.em.fork();
const uniq = () => randomBytes(32).toString('hex');

beforeAll(async () => {
  db = await testDb();
  app = createApp({ orm: db.orm, config: db.config });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

describe('generateCode', () => {
  it('uses the name, skips ambiguous letters, ends in a digit', () => {
    expect(generateCode('Aarav', 0, () => 0.99)).toBe('AARAV9');
    expect(generateCode('Olivia Iyer', 0, () => 0)).toMatch(CODE);
    expect(generateCode('Olivia Iyer', 0, () => 0).startsWith('LVAYE')).toBe(true);
    expect(generateCode('Ab', 0, () => 0)).toBe('ABAAA2');
    expect(generateCode('Aarav', 10, () => 0)).toBe('AAAAA2');
    expect(generateCode('1234', 0)).toMatch(CODE);
  });
});

describe('GET /v1/referrals/me', () => {
  it('creates a stable code and counts joined friends', async () => {
    const a = await createUser(em(), { name: 'Aarav' });
    const auth = `Bearer ${await signAccessToken(db.config, a.id)}`;
    const first = await request(app).get('/v1/referrals/me').set('Authorization', auth);
    expect(first.status).toBe(200);
    expect(first.body.code).toMatch(CODE);
    expect(first.body.code.startsWith('AARAV')).toBe(true);
    expect(first.body).toMatchObject({ joined: 0, freeMonthsEarned: 0 });
    const second = await request(app).get('/v1/referrals/me').set('Authorization', auth);
    expect(second.body.code).toBe(first.body.code);

    const n = await createUser(em());
    expect(await redeemReferral(em(), n.id, first.body.code, entitlements, uniq())).toBe('redeemed');
    const after = await request(app).get('/v1/referrals/me').set('Authorization', auth);
    expect(after.body).toMatchObject({ joined: 1, freeMonthsEarned: 1 });
  });

  it('retries on a collision and gives up after many', async () => {
    const holder = await createUser(em(), { referralCode: 'AAAAA2' });
    const b = await createUser(em(), { name: '' });
    // First attempts collide with AAAAA2, later ones use a different digit.
    let calls = 0;
    const rng = () => (calls++ < 6 ? 0 : 0.5);
    const code = await ensureReferralCode(em(), b.id, rng);
    expect(code).not.toBe('AAAAA2');
    expect(code).toMatch(CODE);
    expect(holder.referralCode).toBe('AAAAA2');
    expect((await referralStats(em(), b.id)).code).toBe(code);

    const c = await createUser(em(), { name: '' });
    await expect(ensureReferralCode(em(), c.id, () => 0)).rejects.toMatchObject({ status: 500 });
  });

  it('a concurrent claim by another request wins and is returned', async () => {
    const u = await createUser(em());
    const stale = em();
    await stale.findOneOrFail((await import('../../../src/modules/users/user.entity.js')).UserSchema, { id: u.id });
    // Another request sets the code after `stale` loaded the user with no code.
    await em().getConnection().execute(`update users set referral_code = 'WINNR2' where id = '${u.id}'`);
    expect(await ensureReferralCode(stale, u.id)).toBe('WINNR2');
  });
});

describe('claim race', () => {
  it('retries the next candidate on a unique violation and rethrows other errors', async () => {
    const u = await createUser(em());
    const e = em();
    const real = e.execute.bind(e);
    const spy = vi.spyOn(e, 'execute').mockRejectedValueOnce(Object.assign(new Error('dup'), { code: '23505' }));
    expect(await ensureReferralCode(e, u.id)).toMatch(CODE);
    expect(spy).toHaveBeenCalledTimes(2);
    spy.mockRestore();
    void real;
    const v = await createUser(em());
    const e2 = em();
    vi.spyOn(e2, 'execute').mockRejectedValueOnce(new Error('boom'));
    await expect(ensureReferralCode(e2, v.id)).rejects.toThrow('boom');
  });
});

describe('redeemReferral', () => {
  it('grants both users 30 days once; idempotent; not self; bad code', async () => {
    grants.length = 0;
    const referrer = await createUser(em());
    const code = await ensureReferralCode(em(), referrer.id);
    const fresh = await createUser(em());

    expect(await redeemReferral(em(), fresh.id, code.toLowerCase() + ' ', entitlements, uniq())).toBe('redeemed');
    expect(grants).toEqual([[fresh.id, 30], [referrer.id, 30]]);

    expect(await redeemReferral(em(), fresh.id, code, entitlements, uniq())).toBe('already_redeemed');
    const other = await createUser(em());
    const otherCode = await ensureReferralCode(em(), other.id);
    expect(await redeemReferral(em(), fresh.id, otherCode, entitlements, uniq())).toBe('already_redeemed');
    expect(grants).toHaveLength(2);

    expect(await redeemReferral(em(), referrer.id, code, entitlements, uniq())).toBe('self');
    expect(await redeemReferral(em(), fresh.id, 'ZZZZZ9', entitlements, uniq())).toBe('invalid_code');
    expect(grants).toHaveLength(2);
  });

  it('ignores deleted referrers and rolls back if a grant fails', async () => {
    const gone = await createUser(em(), { deletedAt: new Date() });
    const goneCode = await ensureReferralCode(em(), gone.id);
    const n = await createUser(em());
    expect(await redeemReferral(em(), n.id, goneCode, entitlements, uniq())).toBe('invalid_code');

    const r = await createUser(em());
    const code = await ensureReferralCode(em(), r.id);
    await expect(redeemReferral(em(), n.id, code, noPremium, uniq())).rejects.toThrow('not wired');
    expect(await redeemReferral(em(), n.id, code, entitlements, uniq())).toBe('redeemed');
  });
});

describe('redeemReferral once per person', () => {
  it('the same hash cannot redeem twice, even for a new account; no second grant', async () => {
    grants.length = 0;
    const referrer = await createUser(em());
    const code = await ensureReferralCode(em(), referrer.id);
    const hash = uniq();
    const first = await createUser(em());
    expect(await redeemReferral(em(), first.id, code, entitlements, hash)).toBe('redeemed');
    const again = await createUser(em());
    expect(await redeemReferral(em(), again.id, code, entitlements, hash)).toBe('already_redeemed');
    expect(grants).toHaveLength(2);
    expect((await referralStats(em(), referrer.id)).joined).toBe(1);
  });
});

describe('refereeHash', () => {
  const pepper = 'p'.repeat(32);
  it('is a stable HMAC per phone, else per Firebase uid, else per Truecaller id', () => {
    const phone = refereeHash(pepper, { phone: '+919800000001', firebaseUid: 'u1' });
    expect(phone).toMatch(/^[0-9a-f]{64}$/);
    expect(refereeHash(pepper, { phone: '+919800000001' })).toBe(phone);
    expect(refereeHash(pepper, { phone: '+919800000002' })).not.toBe(phone);
    expect(refereeHash('q'.repeat(32), { phone: '+919800000001' })).not.toBe(phone);
    const uid = refereeHash(pepper, { firebaseUid: 'u1' });
    expect(uid).not.toBe(phone);
    expect(refereeHash(pepper, { truecallerId: 'u1' })).toBe(uid);
    expect(refereeHash(pepper, { firebaseUid: 'u2' })).not.toBe(uid);
  });
});

describe('refereeHashes', () => {
  const pepper = 'p'.repeat(32);
  it('stores the phone, else the provider sub; the old uid hash is still recognised', () => {
    const sub = refereeHashes(pepper, { firebaseUid: 'new-uid', providerIds: ['google.com:42'] });
    expect(sub[0]).toBe(refereeHashes(pepper, { firebaseUid: 'other-uid', providerIds: ['google.com:42'] })[0]);
    expect(sub[0]).not.toBe(refereeHashes(pepper, { providerIds: ['apple.com:42'] })[0]);
    expect(sub).toContain(refereeHash(pepper, { firebaseUid: 'new-uid' }));
    const phone = refereeHashes(pepper, { phone: '+919800000001', providerIds: ['google.com:42'] });
    expect(phone[0]).toBe(refereeHash(pepper, { phone: '+919800000001' }));
    expect(phone).toContain(sub[0]);
    expect(refereeHashes(pepper, { firebaseUid: 'u1' })).toEqual([refereeHash(pepper, { firebaseUid: 'u1' })]);
  });
});

describe('referral farming by re-creating the account', () => {
  it('a new Firebase uid for the same Google user does not redeem again, and an old uid-hashed row still counts', async () => {
    const referrer = await createUser(em());
    const code = await ensureReferralCode(em(), referrer.id);
    const hook = referralOnNewUser(db.config, entitlements);
    const signUp = async (identity: VerifiedIdentity) => {
      const u = await createUser(em());
      await em().transactional((tem) => hook(tem, u.id, code, identity));
    };
    const joined = async () => (await referralStats(em(), referrer.id)).joined;

    await signUp({ firebaseUid: 'uid-first', providerIds: ['google.com:sub-farm'] });
    await signUp({ firebaseUid: 'uid-second', providerIds: ['google.com:sub-farm'] });
    expect(await joined()).toBe(1);

    // A row written before provider ids were hashed: keyed on the Firebase uid.
    const old = await createUser(em());
    await redeemReferral(em(), old.id, code, entitlements, refereeHash(db.config.REGISTRY_PEPPER, { firebaseUid: 'uid-old' }));
    await signUp({ firebaseUid: 'uid-old', providerIds: ['google.com:sub-old'] });
    expect(await joined()).toBe(2);
  });
});

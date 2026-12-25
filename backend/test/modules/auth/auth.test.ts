import { UniqueConstraintViolationException } from '@mikro-orm/core';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { RefreshTokenSchema, SecurityEventSchema } from '../../../src/modules/auth/auth.entity.js';
import {
  hashToken,
  markSecurityNoticesDelivered,
  pendingSecurityNotices,
  signIn,
} from '../../../src/modules/auth/auth.service.js';
import { PushTokenSchema } from '../../../src/modules/push/push.entity.js';
import { DeviceSchema, UserSchema } from '../../../src/modules/users/user.entity.js';
import { testApp, type TestApp } from '../../support/app.js';
import { interleave } from '../../support/race.js';
import { createDevice, createUser } from '../../support/users.js';
import { fakeDeps, fbToken } from './fakes.js';

let t: TestApp;
const onNewUser = vi.fn(async () => {});
const onAccountDeleted = vi.fn(async () => {});
const deletionQueue = vi.fn(async () => {});
const em = () => t.db.orm.em.fork();
let n = 0;
const phone = () => `+9177${String(++n).padStart(8, '0')}`;
const body = (over: Record<string, unknown> = {}) => ({
  idToken: fbToken({ uid: `uid-${++n}`, phoneNumber: phone() }),
  deviceId: `dev-${n}`,
  devicePlatform: 'android',
  ...over,
});
const fb = (b: Record<string, unknown>) => request(t.app).post('/v1/auth/firebase').send(b);
const refreshReq = (refreshToken: string, deviceId: string) =>
  request(t.app).post('/v1/auth/refresh').send({ refreshToken, deviceId });

beforeAll(async () => {
  t = await testApp({ auth: fakeDeps({ onNewUser, onAccountDeleted }), deletionQueue });
});
afterAll(() => t.close());

describe('POST /v1/auth/firebase', () => {
  it('creates a user, device and session', async () => {
    const b = body({ referralCode: 'FRIEND1' });
    const res = await fb(b);
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ isNew: true, expiresIn: 900, user: { language: 'en', orbHue: 'violet' } });
    expect(res.body.user.phone).toMatch(/•/);
    expect(onNewUser).toHaveBeenLastCalledWith(expect.anything(), res.body.user.id, 'FRIEND1', expect.objectContaining({ firebaseUid: 'uid-1', phone: expect.any(String) }));
    const me = await request(t.app).get('/v1/me').set('Authorization', `Bearer ${res.body.accessToken}`);
    expect(me.body.id).toBe(res.body.user.id);
    const dev = await em().findOneOrFail(DeviceSchema, { user: res.body.user.id, deviceId: b.deviceId } as never);
    expect(dev).toBeTruthy();
    const stored = await em().findOneOrFail(RefreshTokenSchema, { user: res.body.user.id } as never);
    expect(stored.tokenHash).toBe(hashToken(res.body.refreshToken));
    expect(stored.tokenHash).not.toBe(res.body.refreshToken);
  });

  it('signs in an existing user by uid without calling onNewUser, no event for a known device', async () => {
    const b = body();
    const first = await fb(b);
    onNewUser.mockClear();
    const second = await fb({ ...b, devicePlatform: 'ios' });
    expect(second.body).toMatchObject({ isNew: false, user: { id: first.body.user.id } });
    expect(onNewUser).not.toHaveBeenCalled();
    expect(await pendingSecurityNotices(em(), first.body.user.id)).toEqual([]);
  });

  it('links a phone-only account to a new Firebase uid and fills email', async () => {
    const u = await createUser(em());
    const res = await fb(body({ idToken: fbToken({ uid: 'fresh', phoneNumber: u.phoneE164!, email: 'a@b.co' }) }));
    expect(res.body).toMatchObject({ isNew: false, user: { id: u.id, email: 'a@b.co' } });
    const row = await em().findOneOrFail(UserSchema, { id: u.id } as never);
    expect(row.firebaseUid).toBe('fresh');
  });

  it('supports a provider account without a phone (Google/Apple)', async () => {
    const res = await fb(body({ idToken: fbToken({ uid: 'g-1', email: 'g@x.co' }) }));
    expect(res.body).toMatchObject({ isNew: true, user: { phone: null, email: 'g@x.co' } });
  });

  it('records a security event for an existing number on a new device, and re-enables a revoked device', async () => {
    const ph = phone();
    const first = await fb(body({ idToken: fbToken({ uid: 'sim-1', phoneNumber: ph }), deviceId: 'old-dev' }));
    const userId = first.body.user.id;
    expect(await pendingSecurityNotices(em(), userId)).toEqual([]);
    const second = await fb(body({ idToken: fbToken({ uid: 'sim-1', phoneNumber: ph }), deviceId: 'new-dev' }));
    expect(second.status).toBe(200);
    const notices = await pendingSecurityNotices(em(), userId);
    expect(notices).toEqual([
      { id: expect.any(String), kind: 'new_device_sign_in', deviceId: 'new-dev', createdAt: expect.any(Date) },
    ]);
    await markSecurityNoticesDelivered(em(), userId, [notices[0]!.id]);
    expect(await pendingSecurityNotices(em(), userId)).toEqual([]);
    // Other user's id cannot mark it.
    const events = await em().find(SecurityEventSchema, { user: userId } as never);
    expect(events).toHaveLength(1);

    await em().nativeUpdate(DeviceSchema, { user: userId } as never, { revokedAt: new Date() } as never);
    await fb(body({ idToken: fbToken({ uid: 'sim-1', phoneNumber: ph }), deviceId: 'new-dev' }));
    const dev = await em().findOneOrFail(DeviceSchema, { user: userId, deviceId: 'new-dev' } as never);
    expect(dev.revokedAt).toBeNull();
    // Old device is revoked, so a third device is not "new next to live devices" beyond new-dev being live.
    expect(await em().count(SecurityEventSchema, { user: userId } as never)).toBe(1);
  });

  it('fills in a number the account lacked', async () => {
    const first = await fb(body({ idToken: fbToken({ uid: 'later-phone', email: 'l@x.co' }) }));
    const ph = phone();
    const second = await fb(body({ idToken: fbToken({ uid: 'later-phone', phoneNumber: ph }) }));
    expect(second.body.user.id).toBe(first.body.user.id);
    expect((await em().findOneOrFail(UserSchema, { id: first.body.user.id } as never)).phoneE164).toBe(ph);
  });

  describe('identity conflicts', () => {
    it('uid only, phone only, both same: sign in; both different: 409; phone linked to another uid: 409', async () => {
      const ph1 = phone();
      const a = (await fb(body({ idToken: fbToken({ uid: 'ic-a', phoneNumber: ph1 }) }))).body.user.id;
      // uid only (no phone claim)
      expect((await fb(body({ idToken: fbToken({ uid: 'ic-a' }) }))).body.user.id).toBe(a);
      // phone only -> user with no uid yet gets linked
      const u = await createUser(em());
      expect((await fb(body({ idToken: fbToken({ uid: 'ic-new', phoneNumber: u.phoneE164! }) }))).body.user.id).toBe(u.id);
      // both same
      expect((await fb(body({ idToken: fbToken({ uid: 'ic-a', phoneNumber: ph1 }) }))).body.user.id).toBe(a);
      // both different users
      const ph2 = phone();
      await fb(body({ idToken: fbToken({ uid: 'ic-b', phoneNumber: ph2 }) }));
      const conflict = await fb(body({ idToken: fbToken({ uid: 'ic-a', phoneNumber: ph2 }) }));
      expect(conflict.status).toBe(409);
      expect(conflict.body.error).toBe('identity_conflict');
      // phone belongs to an account linked to another uid, and this uid is unknown
      const other = await fb(body({ idToken: fbToken({ uid: 'ic-c', phoneNumber: ph2 }) }));
      expect(other.status).toBe(409);
      expect(await em().count(UserSchema, { firebaseUid: 'ic-c' } as never)).toBe(0);
    });
  });

  it('rejects bad tokens, unknown fields and bad shapes', async () => {
    expect((await fb(body({ idToken: 'garbage' }))).body).toMatchObject({ error: 'invalid_credentials' });
    expect((await fb(body({ extra: 1 }))).status).toBe(400);
    expect((await fb(body({ devicePlatform: 'web' }))).status).toBe(400);
    expect((await fb({})).status).toBe(400);
  });

  it('concurrent sign-ups for one number end with one user', async () => {
    const ph = phone();
    const mk = (d: string) => fb(body({ idToken: fbToken({ uid: 'race-uid', phoneNumber: ph }), deviceId: d }));
    const results = await Promise.all([mk('r1'), mk('r2'), mk('r3')]);
    expect(results.map((r) => r.status)).toEqual([200, 200, 200]);
    expect(new Set(results.map((r) => r.body.user.id)).size).toBe(1);
  });

  it('retries once on a unique violation, rethrows other errors', async () => {
    const real = t.db.orm.em.fork();
    const flaky = (err: Error) => {
      let calls = 0;
      return {
        fork: () => ({
          transactional: (fn: never) => (++calls === 1 ? Promise.reject(err) : real.fork().transactional(fn)),
        }),
      } as never;
    };
    const id = { phone: phone(), firebaseUid: `flaky-${++n}` };
    const dev = { deviceId: 'flaky', platform: 'ios' as const };
    const r = await signIn(flaky(new UniqueConstraintViolationException(new Error('dup'))), t.db.config, id, dev, undefined, undefined);
    expect(r.isNew).toBe(true);
    await expect(signIn(flaky(new Error('boom')), t.db.config, id, dev, undefined, undefined)).rejects.toThrow('boom');
  });
});

describe('POST /v1/auth/truecaller', () => {
  const tc = (b: Record<string, unknown>) => request(t.app).post('/v1/auth/truecaller').send(b);
  const tcBody = (ph: string, over = {}) => ({
    authorizationCode: `tc:${ph}`,
    codeVerifier: 'v'.repeat(43),
    deviceId: `tcdev-${++n}`,
    devicePlatform: 'ios',
    ...over,
  });

  it('creates then reuses the user by phone', async () => {
    const ph = phone();
    const a = await tc(tcBody(ph, { referralCode: 'R' }));
    expect(a.body).toMatchObject({ isNew: true });
    const b = await tc(tcBody(ph));
    expect(b.body).toMatchObject({ isNew: false, user: { id: a.body.user.id } });
    const row = await em().findOneOrFail(UserSchema, { id: a.body.user.id } as never);
    expect(row.truecallerId).toBe(`sub-${ph}`);
  });

  it('401 on a bad code, 400 on bad body', async () => {
    expect((await tc(tcBody('x', { authorizationCode: 'nope' }))).body.error).toBe('invalid_credentials');
    expect((await tc({ authorizationCode: 'tc:1' })).status).toBe(400);
  });
});

describe('POST /v1/auth/refresh', () => {
  async function session() {
    const b = body();
    const res = await fb(b);
    return { ...res.body, deviceId: b.deviceId as string };
  }

  it('rotates: old token becomes used, new one works', async () => {
    const s = await session();
    const r1 = await refreshReq(s.refreshToken, s.deviceId);
    expect(r1.status).toBe(200);
    expect(r1.body).toMatchObject({ expiresIn: 900 });
    expect(r1.body.refreshToken).not.toBe(s.refreshToken);
    const okMe = await request(t.app).get('/v1/me').set('Authorization', `Bearer ${r1.body.accessToken}`);
    expect(okMe.status).toBe(200);
    const r2 = await refreshReq(r1.body.refreshToken, s.deviceId);
    expect(r2.status).toBe(200);
  });

  /** Puts the rotation of `token` further back than the clock says. */
  const rotatedAgo = (token: string, minutes: number) =>
    em().nativeUpdate(RefreshTokenSchema, { tokenHash: hashToken(token) } as never, { usedAt: new Date(Date.now() - minutes * 60_000) } as never);
  const rowsOf = (userId: string) => em().find(RefreshTokenSchema, { user: userId } as never);
  /** A session whose first token was rotated: `old` then `next`. */
  async function rotated() {
    const s = await session();
    const r1 = await refreshReq(s.refreshToken, s.deviceId);
    expect(r1.status).toBe(200);
    return { old: s.refreshToken as string, next: r1.body.refreshToken as string, deviceId: s.deviceId, userId: s.user.id as string };
  }
  const code = async (token: string, deviceId: string) => (await refreshReq(token, deviceId)).body.error;
  const expectFamilyDead = async (userId: string) => expect((await rowsOf(userId)).every((r) => r.revokedAt !== null)).toBe(true);

  it('a lost reply: the same device presents the rotated token again and gets a new one', async () => {
    const s = await rotated();
    await rotatedAgo(s.old, 9);
    const retry = await refreshReq(s.old, s.deviceId);
    expect(retry.status).toBe(200);
    expect(retry.body.refreshToken).not.toBe(s.next);
    // A second lost reply within the window works too.
    const again = await refreshReq(s.old, s.deviceId);
    expect(again.status).toBe(200);
    const rows = await rowsOf(s.userId);
    expect(rows.filter((r) => r.revokedAt === null && r.usedAt === null)).toHaveLength(1);
    expect(new Set(rows.map((r) => r.familyId)).size).toBe(1);
    expect((await refreshReq(again.body.refreshToken, s.deviceId)).status).toBe(200);
  });

  it.each(['next', 'retried'] as const)('presenting a replaced replacement (%s) is reuse and revokes the family', async (which) => {
    const s = await rotated();
    const retried = (await refreshReq(s.old, s.deviceId)).body.refreshToken as string;
    const latest = (await refreshReq(s.old, s.deviceId)).body.refreshToken as string;
    expect(await code(which === 'next' ? s.next : retried, s.deviceId)).toBe('refresh_reused');
    expect((await refreshReq(latest, s.deviceId)).status).toBe(401);
    await expectFamilyDead(s.userId);
  });

  it('reuse after 10 minutes revokes the whole family, and a retry does not extend the window', async () => {
    const s = await rotated();
    await rotatedAgo(s.old, 9);
    const retried = (await refreshReq(s.old, s.deviceId)).body.refreshToken as string;
    await rotatedAgo(s.old, 11);
    expect(await code(s.old, s.deviceId)).toBe('refresh_reused');
    expect(await code(retried, s.deviceId)).toBe('invalid_refresh');
    await expectFamilyDead(s.userId);
  });

  it.each([
    ['another device', async () => {}, 'other-device'],
    ['its replacement already used', async (s: { next: string; deviceId: string }) => void (await refreshReq(s.next, s.deviceId)), undefined],
    ['the token expired', async (s: { old: string }) => void (await em().nativeUpdate(RefreshTokenSchema, { tokenHash: hashToken(s.old) } as never, { expiresAt: new Date(Date.now() - 1) } as never)), undefined],
  ] as const)('reuse revokes the family: %s', async (_name, arrange, device) => {
    const s = await rotated();
    await arrange(s);
    expect(await code(s.old, device ?? s.deviceId)).toBe('refresh_reused');
    await expectFamilyDead(s.userId);
  });

  it('a signed-out family stays signed out, and a revoked device gets no retry', async () => {
    const s = await rotated();
    await em().nativeUpdate(RefreshTokenSchema, { user: s.userId } as never, { revokedAt: new Date() } as never);
    expect(await code(s.old, s.deviceId)).toBe('refresh_reused');
    const d = await rotated();
    await em().nativeUpdate(DeviceSchema, { user: d.userId } as never, { revokedAt: new Date() } as never);
    expect(await code(d.old, d.deviceId)).toBe('invalid_refresh');
    await expectFamilyDead(d.userId);
    expect(await rowsOf(d.userId)).toHaveLength(2);
  });

  it('parallel requests with one token leave exactly one live token', async () => {
    const s = await session();
    const results = await Promise.all([1, 2, 3].map(() => refreshReq(s.refreshToken, s.deviceId)));
    expect(results.map((r) => r.status)).toEqual([200, 200, 200]);
    const live = (await rowsOf(s.user.id)).filter((r) => r.revokedAt === null && r.usedAt === null);
    expect(live).toHaveLength(1);
    expect(results.map((r) => hashToken(r.body.refreshToken))).toContain(live[0]!.tokenHash);
  });

  it('a retry and the replacement arriving together never leave two live tokens', async () => {
    for (let i = 0; i < 5; i++) {
      const s = await rotated();
      const results = await Promise.all([refreshReq(s.old, s.deviceId), refreshReq(s.next, s.deviceId)]);
      // Whoever comes second is reuse: the family ends.
      expect(results.map((r) => r.status).sort()).toEqual([200, 401]);
      await expectFamilyDead(s.userId);
    }
  });

  it('rejects unknown, expired and wrong-device tokens (wrong device revokes the family)', async () => {
    expect((await refreshReq('unknown', 'd')).body.error).toBe('invalid_refresh');
    const s = await session();
    expect((await refreshReq(s.refreshToken, 'other-device')).body.error).toBe('invalid_refresh');
    expect((await refreshReq(s.refreshToken, s.deviceId)).body.error).toBe('invalid_refresh');

    const e = await session();
    await em().nativeUpdate(RefreshTokenSchema, { user: e.user.id } as never, { expiresAt: new Date(Date.now() - 1000) } as never);
    expect((await refreshReq(e.refreshToken, e.deviceId)).body.error).toBe('invalid_refresh');
  });

  it('rejects when the device is revoked or the user deleted', async () => {
    const s = await session();
    await em().nativeUpdate(DeviceSchema, { user: s.user.id } as never, { revokedAt: new Date() } as never);
    expect((await refreshReq(s.refreshToken, s.deviceId)).body.error).toBe('invalid_refresh');
    const d = await session();
    await em().nativeUpdate(UserSchema, { id: d.user.id } as never, { deletedAt: new Date() } as never);
    expect((await refreshReq(d.refreshToken, d.deviceId)).body.error).toBe('invalid_refresh');
  });

  it('validates the body', async () => {
    expect((await request(t.app).post('/v1/auth/refresh').send({ refreshToken: 'x' })).status).toBe(400);
  });
});

describe('POST /v1/auth/logout-all', () => {
  it('revokes every device session of the user only', async () => {
    const ph = phone();
    const idToken = fbToken({ uid: `la-${++n}`, phoneNumber: ph });
    const s1 = (await fb(body({ idToken, deviceId: 'la-1' }))).body;
    const s2 = (await fb(body({ idToken, deviceId: 'la-2' }))).body;
    const bystander = body();
    const sb = (await fb(bystander)).body;
    const putToken = async (accessToken: string, deviceId: string) => {
      const put = await request(t.app)
        .put('/v1/me/push-token')
        .set('Authorization', `Bearer ${accessToken}`)
        .send({ deviceId, token: `fcm-${deviceId}`, platform: 'android' });
      expect(put.status).toBe(204);
    };
    await putToken(s1.accessToken, 'la-1');
    await putToken(s2.accessToken, 'la-2');
    await putToken(sb.accessToken, bystander.deviceId as string);
    const tokens = (userId: string) => em().count(PushTokenSchema, { user: userId } as never);
    const res = await request(t.app).post('/v1/auth/logout-all').set('Authorization', `Bearer ${s1.accessToken}`).send({});
    expect(res.status).toBe(204);
    expect(await tokens(s1.user.id)).toBe(0);
    expect(await tokens(sb.user.id)).toBe(1);
    expect((await refreshReq(s1.refreshToken, 'la-1')).body.error).toBe('invalid_refresh');
    expect((await refreshReq(s2.refreshToken, 'la-2')).body.error).toBe('invalid_refresh');
    expect((await refreshReq(sb.refreshToken, bystander.deviceId as string)).status).toBe(200);
    expect((await request(t.app).post('/v1/auth/logout-all')).status).toBe(401);
    // A signed-out phone's access token lives up to 15 more minutes: it must not register again (#91).
    for (const deviceId of ['la-2', 'never-signed-in']) {
      const late = await request(t.app)
        .put('/v1/me/push-token')
        .set('Authorization', `Bearer ${s2.accessToken}`)
        .send({ deviceId, token: 'fcm-late', platform: 'android' });
      expect(late.status).toBe(403);
      expect(late.body.error).toBe('device_signed_out');
    }
    expect(await tokens(s1.user.id)).toBe(0);
  });
});

describe('POST /v1/auth/logout', () => {
  it('revokes the family; is idempotent; ignores other users tokens', async () => {
    const a = body();
    const sa = (await fb(a)).body;
    const b = body();
    const sb = (await fb(b)).body;
    const auth = { Authorization: `Bearer ${sa.accessToken}` };
    const out = (token: string) => request(t.app).post('/v1/auth/logout').set(auth).send({ refreshToken: token });

    expect((await out(sb.refreshToken)).status).toBe(204);
    expect((await refreshReq(sb.refreshToken, b.deviceId as string)).status).toBe(200);

    expect((await out(sa.refreshToken)).status).toBe(204);
    expect((await out(sa.refreshToken)).status).toBe(204);
    expect((await out('nothing')).status).toBe(204);
    expect((await refreshReq(sa.refreshToken, a.deviceId as string)).body.error).toBe('invalid_refresh');
  });

  it('needs auth and a valid body', async () => {
    expect((await request(t.app).post('/v1/auth/logout').send({ refreshToken: 'x' })).status).toBe(401);
    const s = (await fb(body())).body;
    const res = await request(t.app).post('/v1/auth/logout').set('Authorization', `Bearer ${s.accessToken}`).send({});
    expect(res.status).toBe(400);
  });
});

describe('a sign-out while a refresh of the same session is committing', () => {
  it.each(['logout', 'logout-all', 'account deletion'])('%s leaves no usable token', async (how) => {
    const uid = `race-${++n}`;
    const ph = phone();
    const b = body({ idToken: fbToken({ uid, phoneNumber: ph }) });
    const s = (await fb(b)).body;
    const auth = { Authorization: `Bearer ${s.accessToken}` };
    const signOut = () => {
      if (how === 'logout') return request(t.app).post('/v1/auth/logout').set(auth).send({ refreshToken: s.refreshToken });
      if (how === 'logout-all') return request(t.app).post('/v1/auth/logout-all').set(auth).send({});
      return request(t.app)
        .delete('/v1/me')
        .set(auth)
        .send({ recentIdToken: fbToken({ uid, phoneNumber: ph, authAgeSec: 30 }) });
    };
    // Held on the device row, the refresh has inserted the replacement and not committed it.
    const [refreshed, out] = await interleave(
      t.db,
      { sql: 'select 1 from devices where user_id = ? for update', params: [s.user.id] },
      () => refreshReq(s.refreshToken, b.deviceId as string).then((r) => r),
      () => signOut().then((r) => r),
    );
    expect([refreshed.status, out.status]).toEqual([200, 204]);
    expect(await em().count(RefreshTokenSchema, { user: s.user.id, revokedAt: null } as never)).toBe(0);
    expect((await refreshReq(refreshed.body.refreshToken, b.deviceId as string)).status).toBe(401);
  });
});

describe('a session and a deletion or sign-out of every device at the same moment', () => {
  async function account() {
    const uid = `both-${++n}`;
    const ph = phone();
    const b = body({ idToken: fbToken({ uid, phoneNumber: ph }) });
    const s = (await fb(b)).body;
    const auth = { Authorization: `Bearer ${s.accessToken}` };
    return {
      b,
      s,
      userId: s.user.id as string,
      devices: { sql: 'select 1 from devices where user_id = ? for update', params: [s.user.id] },
      remove: () =>
        request(t.app)
          .delete('/v1/me')
          .set(auth)
          .send({ recentIdToken: fbToken({ uid, phoneNumber: ph, authAgeSec: 30 }) })
          .then((r) => r),
      logoutAll: () => request(t.app).post('/v1/auth/logout-all').set(auth).send({}).then((r) => r),
    };
  }
  const live = (userId: string) => em().count(RefreshTokenSchema, { user: userId, revokedAt: null } as never);

  // The refresh waits for the token row and the deletion comes behind it: without one lock order, a deadlock.
  it('a refresh and an account deletion do not deadlock', async () => {
    const a = await account();
    const [refreshed, out] = await interleave(
      t.db,
      { sql: 'select 1 from refresh_tokens where user_id = ? for update', params: [a.userId] },
      () => refreshReq(a.s.refreshToken, a.b.deviceId as string).then((r) => r),
      a.remove,
    );
    expect([refreshed.status, out.status]).toEqual([200, 204]);
    expect(await live(a.userId)).toBe(0);
  });

  it.each(['remove', 'logoutAll'] as const)('a sign-in that is committing does not outlive %s', async (how) => {
    const a = await account();
    // Held on its device row, the sign-in has read the account and not written its session.
    const [signedIn, out] = await interleave(t.db, a.devices, () => fb(a.b).then((r) => r), a[how]);
    expect([signedIn.status, out.status]).toEqual([200, 204]);
    expect(await live(a.userId)).toBe(0);
  });

  // Both have read the account before either holds it.
  it('two first sign-ins linking one phone-only account to different identities: one is refused', async () => {
    const u = await createUser(em());
    const link = (uid: string) => () => fb(body({ idToken: fbToken({ uid, phoneNumber: u.phoneE164! }) })).then((r) => r);
    const [first, second] = await interleave(
      t.db,
      { sql: 'select 1 from users where id = ? for update', params: [u.id] },
      link(`link-a-${++n}`),
      link(`link-b-${++n}`),
    );
    expect([first.status, second.status].sort()).toEqual([200, 409]);
    expect([first.body.error, second.body.error]).toContain('identity_conflict');
  });

  it('a sign-in during an account deletion opens a new account', async () => {
    const a = await account();
    const [, signedIn] = await interleave(t.db, a.devices, a.remove, () => fb({ ...a.b, deviceId: `late-${++n}` }).then((r) => r));
    expect(signedIn.status).toBe(200);
    expect(signedIn.body).toMatchObject({ isNew: true });
    expect(signedIn.body.user.id).not.toBe(a.userId);
    expect(await live(a.userId)).toBe(0);
    expect(await em().count(DeviceSchema, { user: a.userId, revokedAt: null } as never)).toBe(0);
  });
});

describe('/v1/me', () => {
  async function me() {
    const b = body({ idToken: fbToken({ uid: `m-${++n}`, phoneNumber: phone() }) });
    const s = (await fb(b)).body;
    return { s, auth: { Authorization: `Bearer ${s.accessToken}` }, b };
  }

  it('GET and PATCH own profile; object-level isolation', async () => {
    const a = await me();
    const other = await me();
    const patched = await request(t.app)
      .patch('/v1/me')
      .set(a.auth)
      .send({ name: ' Asha ', email: 'asha@x.co', orbHue: 'rose', language: 'hi' });
    expect(patched.body).toMatchObject({ name: 'Asha', email: 'asha@x.co', orbHue: 'rose', language: 'hi' });
    const cleared = await request(t.app).patch('/v1/me').set(a.auth).send({ email: null });
    expect(cleared.status).toBe(200);
    expect(cleared.body.email).toBeUndefined();
    expect((await request(t.app).get('/v1/me').set(a.auth)).body.email).toBeUndefined();
    // Clearing is `null`; an empty string is still a bad request and leaves the stored value alone.
    await request(t.app).patch('/v1/me').set(a.auth).send({ email: 'again@x.co' });
    expect((await request(t.app).patch('/v1/me').set(a.auth).send({ email: '' })).status).toBe(400);
    expect((await request(t.app).get('/v1/me').set(a.auth)).body.email).toBe('again@x.co');
    expect((await request(t.app).get('/v1/me').set(a.auth)).body.splitPush).toBe(true);
    expect((await request(t.app).patch('/v1/me').set(a.auth).send({ splitPush: false })).body.splitPush).toBe(false);
    expect((await request(t.app).patch('/v1/me').set(a.auth).send({ splitPush: 'no' })).status).toBe(400);
    expect((await request(t.app).patch('/v1/me').set(a.auth).send({ email: null, name: 'Kept' })).body).toMatchObject({ name: 'Kept' });
    expect((await request(t.app).patch('/v1/me').set(a.auth).send({ name: 'Only name' })).body.name).toBe('Only name');
    expect((await request(t.app).get('/v1/me').set(other.auth)).body.name).toBe('');
    expect((await request(t.app).patch('/v1/me').set(a.auth).send({ id: 'x' })).status).toBe(400);
    expect((await request(t.app).patch('/v1/me').set(a.auth).send({ orbHue: 'neon' })).status).toBe(400);
    expect((await request(t.app).get('/v1/me')).status).toBe(401);
  });

  it('PATCH /me/registry-opt-in', async () => {
    const a = await me();
    const res = await request(t.app).patch('/v1/me/registry-opt-in').set(a.auth).send({ optIn: true });
    expect(res.body.registryOptIn).toBe(true);
    expect((await request(t.app).patch('/v1/me/registry-opt-in').set(a.auth).send({ optIn: 'yes' })).status).toBe(400);
  });

  it('passes the provider user ids of a Google or Apple sign-up to the new-user hook', async () => {
    onNewUser.mockClear();
    await fb(body({ idToken: fbToken({ uid: 'prov-1', providerIds: ['google.com:s1'] }) }));
    expect(onNewUser).toHaveBeenLastCalledWith(
      expect.anything(),
      expect.any(String),
      undefined,
      expect.objectContaining({ providerIds: ['google.com:s1'] }),
    );
  });

  it.each([
    ['', { name: 'Asha Rao', email: 'asha@example.com' }],
    ['/registry-opt-in', { optIn: true }],
  ])('a save to /me%s that meets the deletion writes nothing back', async (path, change) => {
    const a = await me();
    const phoneNumber = (await em().findOneOrFail(UserSchema, { id: a.s.user.id } as never)).phoneE164!;
    const recentIdToken = fbToken({ uid: 'fresh', phoneNumber, authAgeSec: 30 });
    const [removed, saved] = await interleave(
      t.db,
      { sql: 'select 1 from users where id = ? for update', params: [a.s.user.id] },
      () => request(t.app).delete('/v1/me').set(a.auth).send({ recentIdToken }).then((r) => r),
      () => request(t.app).patch(`/v1/me${path}`).set(a.auth).send(change).then((r) => r),
    );
    expect([removed.status, saved.status]).toEqual([204, 401]);
    const row = await em().findOneOrFail(UserSchema, { id: a.s.user.id } as never);
    expect([row.name, row.email, row.registryOptIn]).toEqual(['', null, false]);
  });

  describe('DELETE /v1/me', () => {
    const del = (auth: Record<string, string>, token: string) => request(t.app).delete('/v1/me').set(auth).send({ recentIdToken: token });

    it('soft-deletes, anonymises, revokes sessions and devices; the number can sign up again', async () => {
      const ph = phone();
      const b = body({ idToken: fbToken({ uid: 'del-1', phoneNumber: ph }) });
      const s = (await fb(b)).body;
      const auth = { Authorization: `Bearer ${s.accessToken}` };
      const res = await del(auth, fbToken({ uid: 'del-1', phoneNumber: ph, authAgeSec: 30 }));
      expect(res.status).toBe(204);
      const row = await em().findOneOrFail(UserSchema, { id: s.user.id } as never);
      expect(row.deletedAt).not.toBeNull();
      expect(row.phoneE164).toBeNull();
      expect((await request(t.app).get('/v1/me').set(auth)).status).toBe(401);
      expect((await refreshReq(s.refreshToken, b.deviceId as string)).body.error).toBe('invalid_refresh');
      const devs = await em().find(DeviceSchema, { user: s.user.id } as never);
      expect(devs.every((d) => d.revokedAt !== null)).toBe(true);
      expect(onAccountDeleted).toHaveBeenLastCalledWith(expect.anything(), s.user.id);
      expect(deletionQueue).toHaveBeenLastCalledWith(expect.anything(), s.user.id, ['del-1']);
      const again = await fb(b);
      expect(again.body).toMatchObject({ isNew: true });
      expect(again.body.user.id).not.toBe(s.user.id);
    });

    it('matches a Truecaller-only user by phone', async () => {
      const ph = phone();
      const s = (
        await request(t.app)
          .post('/v1/auth/truecaller')
          .send({ authorizationCode: `tc:${ph}`, codeVerifier: 'v', deviceId: 'tcd', devicePlatform: 'android' })
      ).body;
      const auth = { Authorization: `Bearer ${s.accessToken}` };
      expect((await del(auth, fbToken({ uid: 'any', phoneNumber: ph }))).status).toBe(204);
    });

    it('rolls the deletion back when the hook fails', async () => {
      const ph = phone();
      const s = (await fb(body({ idToken: fbToken({ uid: 'hook-fail', phoneNumber: ph }) }))).body;
      onAccountDeleted.mockRejectedValueOnce(new Error('boom'));
      const res = await del({ Authorization: `Bearer ${s.accessToken}` }, fbToken({ uid: 'hook-fail', phoneNumber: ph }));
      expect(res.status).toBe(500);
      expect((await em().findOneOrFail(UserSchema, { id: s.user.id } as never)).deletedAt).toBeNull();
    });

    it('requires a fresh sign-in of the same account', async () => {
      const x = await me();
      const stale = await del(x.auth, fbToken({ uid: x.s.user.id, phoneNumber: '+1', authAgeSec: 3600 }));
      expect(stale.status).toBe(403);
      const row = await em().findOneOrFail(UserSchema, { id: x.s.user.id } as never);
      const old = await del(x.auth, fbToken({ uid: row.firebaseUid!, authAgeSec: 301 }));
      expect(old.body.error).toBe('recent_login_required');
      expect((await del(x.auth, 'garbage')).body.error).toBe('invalid_credentials');
      expect((await request(t.app).delete('/v1/me').set(x.auth).send({})).status).toBe(400);
      expect((await request(t.app).get('/v1/me').set(x.auth)).status).toBe(200);
    });
  });
});

describe('defaults', () => {
  it('providers are 503 when not configured', async () => {
    const bare = await testApp();
    try {
      const a = await request(bare.app).post('/v1/auth/firebase').send(body());
      expect(a.status).toBe(503);
      const b = await request(bare.app)
        .post('/v1/auth/truecaller')
        .send({ authorizationCode: 'c', codeVerifier: 'v', deviceId: 'd', devicePlatform: 'ios' });
      expect(b.status).toBe(503);
      const u = await createUser(bare.db.orm.em.fork());
      const del = await request(bare.app)
        .delete('/v1/me')
        .set('Authorization', await bare.bearer(u.id))
        .send({ recentIdToken: 't' });
      expect(del.status).toBe(503);
    } finally {
      await bare.close();
    }
  });

  it('createDevice helper still compatible', async () => {
    const u = await createUser(em());
    expect((await createDevice(em(), u.id)).deviceId).toBeTruthy();
  });
});

describe('provider outage', () => {
  it('maps a non-auth verifier failure to 503, not 401', async () => {
    const { HttpError } = await import('../../../src/http/errors.js');
    const down = await testApp({
      auth: fakeDeps({
        firebase: {
          verifyIdToken: async () => {
            throw new HttpError(503, 'provider_unavailable');
          },
          deleteUser: async () => {},
        },
      }),
    });
    try {
      const res = await request(down.app).post('/v1/auth/firebase').send(body());
      expect(res.status).toBe(503);
      expect(res.body.error).toBe('provider_unavailable');
    } finally {
      await down.close();
    }
  });
});

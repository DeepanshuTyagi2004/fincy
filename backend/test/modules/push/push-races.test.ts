import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { testApp, type TestApp } from '../../support/app.js';
import { interleave } from '../../support/race.js';
import { fakeDeps, fbToken } from '../auth/fakes.js';

/** A push token registration meeting each change of the same session, as at app start. */
let t: TestApp;
let n = 0;

beforeAll(async () => {
  t = await testApp({ auth: fakeDeps(), deletionQueue: async () => {} });
});
afterAll(() => t.close());

async function account() {
  const identity = { uid: `push-race-${++n}`, phoneNumber: `+9166${String(n).padStart(8, '0')}` };
  const signIn = { idToken: fbToken(identity), deviceId: `push-dev-${n}`, devicePlatform: 'android' };
  const s = (await request(t.app).post('/v1/auth/firebase').send(signIn)).body;
  const auth = { Authorization: `Bearer ${s.accessToken}` };
  const register = () =>
    request(t.app)
      .put('/v1/me/push-token')
      .set(auth)
      .send({ deviceId: signIn.deviceId, token: `token-${identity.uid}`, platform: 'android' })
      .then((r) => r);
  const changes = {
    'a refresh': () => request(t.app).post('/v1/auth/refresh').send({ refreshToken: s.refreshToken, deviceId: signIn.deviceId }),
    'a sign-in': () => request(t.app).post('/v1/auth/firebase').send(signIn),
    'a sign-out': () => request(t.app).post('/v1/auth/logout').set(auth).send({ refreshToken: s.refreshToken }),
    'sign out everywhere': () => request(t.app).post('/v1/auth/logout-all').set(auth).send({}),
    'account deletion': () =>
      request(t.app)
        .delete('/v1/me')
        .set(auth)
        .send({ recentIdToken: fbToken({ ...identity, authAgeSec: 30 }) }),
  };
  return { userId: s.user.id as string, token: `token-${identity.uid}`, register, changes };
}

const CHANGES = ['a refresh', 'a sign-in', 'a sign-out', 'sign out everywhere', 'account deletion'] as const;

describe.each(CHANGES)('a push token registration and %s', (what) => {
  const succeeded = (status: number) => expect([200, 204]).toContain(status);
  /** Whichever ran first, a signed-out or deleted account keeps no push token. */
  const forgotten = async (userId: string) => {
    if (what !== 'sign out everywhere' && what !== 'account deletion') return;
    const [row] = await t.db.orm.em.fork().execute('select count(*)::int as c from push_tokens where user_id = ?', [userId]);
    expect(row!.c).toBe(0);
  };

  it('do not deadlock when the registration is first', async () => {
    const a = await account();
    // The same token on someone else's phone: held there, the registration has checked its device and written nothing.
    const other = await account();
    await t.db.orm.em.fork().execute(
      `insert into push_tokens (id, created_at, updated_at, user_id, device_id, token, platform)
       values (gen_random_uuid(), now(), now(), ?, 'old-phone', ?, 'android')`,
      [other.userId, a.token],
    );
    const [registered, changed] = await interleave(
      t.db,
      { sql: 'select 1 from push_tokens where token = ? for update', params: [a.token] },
      a.register,
      () => a.changes[what]().then((r) => r),
    );
    expect(registered.status).toBe(204);
    succeeded(changed.status);
    await forgotten(a.userId);
  });

  it('do not deadlock when the registration is second', async () => {
    const a = await account();
    // No refresh token can be written: the other request is held after its user row and before the device.
    const [changed, registered] = await interleave(
      t.db,
      { sql: 'lock table refresh_tokens in share mode', params: [] },
      () => a.changes[what]().then((r) => r),
      a.register,
    );
    succeeded(changed.status);
    // Only the deletion holds the user row against it; signing out everywhere runs after and forgets the token.
    expect(registered.status).toBe(what === 'account deletion' ? 403 : 204);
    await forgotten(a.userId);
  });
});

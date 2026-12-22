import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { testApp, type TestApp } from '../../support/app.js';
import { fakeDeps, fbToken } from './fakes.js';

let t: TestApp;
beforeAll(async () => {
  t = await testApp({ auth: { ...fakeDeps(), limits: { ipPerMin: 100, refreshIpPerMin: 100, devicePerMin: 3, phonePerHour: 2 } } });
});
afterAll(() => t.close());

const post = (path: string, b: object) => request(t.app).post(path).send(b);
const fb = (uid: string, phoneNumber: string, deviceId: string) =>
  post('/v1/auth/firebase', { idToken: fbToken({ uid, phoneNumber }), deviceId, devicePlatform: 'ios' });

describe('auth rate limits', () => {
  it('limits per device id', async () => {
    for (let i = 0; i < 3; i++) expect((await post('/v1/auth/refresh', { refreshToken: 'x', deviceId: 'dX' })).status).toBe(401);
    const res = await post('/v1/auth/refresh', { refreshToken: 'x', deviceId: 'dX' });
    expect(res.status).toBe(429);
    expect(res.headers['retry-after']).toBeDefined();
    // another device is unaffected; a missing device id shares one bucket
    expect((await post('/v1/auth/refresh', { refreshToken: 'x', deviceId: 'dY' })).status).toBe(401);
    for (let i = 0; i < 3; i++) await post('/v1/auth/refresh', {});
    expect((await post('/v1/auth/refresh', {})).status).toBe(429);
  });

  it('limits per phone across devices, counted only after provider verification', async () => {
    expect((await fb('u1', '+919900000001', 'p1')).status).toBe(200);
    expect((await fb('u1', '+919900000001', 'p2')).status).toBe(200);
    expect((await fb('u1', '+919900000001', 'p3')).status).toBe(429);
    expect((await fb('u2', '+919900000002', 'p4')).status).toBe(200);
    // bad tokens do not burn a phone bucket
    expect((await post('/v1/auth/firebase', { idToken: 'bad', deviceId: 'p5', devicePlatform: 'ios' })).status).toBe(401);
  });

  it('stores hashed keys, never the number', async () => {
    const rows = await t.db.orm.em.fork().getConnection().execute('select key from rate_limits');
    const keys = (rows as { key: string }[]).map((r) => r.key).join(' ');
    expect(keys).toContain('auth-firebase-phone');
    expect(keys).not.toContain('919900000001');
  });

  it('limits per uid when the account has no phone', async () => {
    const g = (d: string) => post('/v1/auth/firebase', { idToken: fbToken({ uid: 'g1' }), deviceId: d, devicePlatform: 'ios' });
    expect((await g('g1')).status).toBe(200);
    expect((await g('g2')).status).toBe(200);
    expect((await g('g3')).status).toBe(429);
  });

  it('by default limits sign-in to 5 a minute per IP, and lets many phones behind one address refresh', async () => {
    const def = await testApp({ auth: { ...fakeDeps(), limits: undefined as never } });
    try {
      const refresh = (i: number) =>
        request(def.app).post('/v1/auth/refresh').send({ refreshToken: 'x', deviceId: `ip-${i}` });
      for (let i = 0; i < 300; i++) expect((await refresh(i)).status).toBe(401);
      expect((await refresh(300)).status).toBe(429);
      const signIn = (i: number) =>
        request(def.app).post('/v1/auth/firebase').send({ idToken: 'bad', deviceId: `s-${i}`, devicePlatform: 'ios' });
      for (let i = 0; i < 5; i++) expect((await signIn(i)).status).toBe(401);
      expect((await signIn(5)).status).toBe(429);
    } finally {
      await def.close();
    }
  });
});

import { SignJWT, generateKeyPair } from 'jose';
import request from 'supertest';
import express from 'express';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../src/app.js';
import { requireAuth } from '../../src/http/auth.js';
import { loadConfig } from '../../src/config.js';
import { importPKCS8 } from 'jose';
import { signAccessToken } from '../../src/http/access-token.js';
import { testApp, type TestApp } from '../support/app.js';

let t: TestApp;
let app: express.Express;
const protectedRoute = express.Router();
beforeAll(async () => {
  t = await testApp();
  protectedRoute.get('/whoami', requireAuth, (req, res) => res.json({ userId: req.userId }));
  app = createApp({ orm: t.db.orm, config: t.db.config, extraRoutes: protectedRoute });
});
afterAll(() => t.close());

async function expectGeneric401(res: request.Response) {
  expect(res.status).toBe(401);
  expect(res.body).toEqual({ error: 'unauthorized', correlationId: res.headers['x-correlation-id'] });
}

describe('requireAuth', () => {
  it('accepts a valid access token and sets req.userId', async () => {
    const res = await request(app).get('/v1/whoami').set('Authorization', await t.bearer('user-1'));
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ userId: 'user-1' });
  });

  it('rejects a missing header', async () => {
    await expectGeneric401(await request(app).get('/v1/whoami'));
  });

  it('rejects a non-bearer scheme', async () => {
    await expectGeneric401(await request(app).get('/v1/whoami').set('Authorization', 'Basic abc'));
  });

  it('rejects garbage', async () => {
    await expectGeneric401(await request(app).get('/v1/whoami').set('Authorization', 'Bearer not.a.jwt'));
  });

  it('rejects a token signed by another key', async () => {
    const other = await generateKeyPair('EdDSA');
    const token = await new SignJWT({})
      .setProtectedHeader({ alg: 'EdDSA' })
      .setSubject('user-1')
      .setIssuer('fincy')
      .setAudience('fincy-api')
      .setExpirationTime('5m')
      .sign(other.privateKey);
    await expectGeneric401(await request(app).get('/v1/whoami').set('Authorization', `Bearer ${token}`));
  });

  it('rejects an expired token', async () => {
    const token = await signAccessToken(t.db.config, 'user-1', -60);
    await expectGeneric401(await request(app).get('/v1/whoami').set('Authorization', `Bearer ${token}`));
  });

  it('rejects a token without a subject', async () => {
    const key = await importPKCS8(t.db.config.JWT_PRIVATE_KEY!, 'EdDSA');
    const token = await new SignJWT({})
      .setProtectedHeader({ alg: 'EdDSA' })
      .setIssuer('fincy')
      .setAudience('fincy-api')
      .setExpirationTime('5m')
      .sign(key);
    await expectGeneric401(await request(app).get('/v1/whoami').set('Authorization', `Bearer ${token}`));
  });

  it('rejects a token without typ at+jwt', async () => {
    const key = await importPKCS8(t.db.config.JWT_PRIVATE_KEY!, 'EdDSA');
    const token = await new SignJWT({})
      .setProtectedHeader({ alg: 'EdDSA' })
      .setSubject('user-1')
      .setIssuer('fincy')
      .setAudience('fincy-api')
      .setExpirationTime('5m')
      .sign(key);
    await expectGeneric401(await request(app).get('/v1/whoami').set('Authorization', `Bearer ${token}`));
  });

  it('rejects a token with the wrong audience', async () => {
    const key = await importPKCS8(t.db.config.JWT_PRIVATE_KEY!, 'EdDSA');
    const token = await new SignJWT({})
      .setProtectedHeader({ alg: 'EdDSA' })
      .setSubject('user-1')
      .setIssuer('fincy')
      .setAudience('somebody-else')
      .setExpirationTime('5m')
      .sign(key);
    await expectGeneric401(await request(app).get('/v1/whoami').set('Authorization', `Bearer ${token}`));
  });

  it('fails closed with 401 when no public key is configured', async () => {
    const cfg = loadConfig({ NODE_ENV: 'test' });
    const a = createApp({ orm: t.db.orm, config: cfg, extraRoutes: protectedRoute });
    await expectGeneric401(await request(a).get('/v1/whoami').set('Authorization', await t.bearer('u')));
  });
});

describe('signAccessToken', () => {
  it('throws when no private key is configured', async () => {
    await expect(signAccessToken(loadConfig({ NODE_ENV: 'test' }), 'u')).rejects.toThrow(/JWT_PRIVATE_KEY/);
  });
});

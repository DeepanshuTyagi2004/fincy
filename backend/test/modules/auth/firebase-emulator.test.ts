import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { loadConfig } from '../../../src/config.js';
import { createFirebaseVerifier } from '../../../src/modules/auth/firebase.js';
import { testApp, type TestApp } from '../../support/app.js';
import { fakeDeps } from './fakes.js';

// Real firebase-admin against the Auth emulator: `docker compose --profile firebase up -d firebase-auth`.
const HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST ?? 'localhost:9099';
const PROJECT = 'demo-fincy';
const up = await fetch(`http://${HOST}/`, { signal: AbortSignal.timeout(1500) }).then(
  () => true,
  () => false,
);

async function emulatorPhoneToken(phoneNumber: string): Promise<string> {
  const base = `http://${HOST}/identitytoolkit.googleapis.com/v1/accounts`;
  const post = async (path: string, body: object) =>
    (await fetch(`${base}:${path}?key=fake`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body),
    }).then((r) => r.json())) as Record<string, string>;
  const { sessionInfo } = await post('sendVerificationCode', { phoneNumber, recaptchaToken: 'x' });
  const codes = (await fetch(`http://${HOST}/emulator/v1/projects/${PROJECT}/verificationCodes`).then((r) =>
    r.json(),
  )) as { verificationCodes: { sessionInfo: string; code: string }[] };
  const code = codes.verificationCodes.find((c) => c.sessionInfo === sessionInfo)!.code;
  return (await post('signInWithPhoneNumber', { sessionInfo, code })).idToken!;
}

describe.skipIf(!up)('Firebase Auth emulator (real firebase-admin)', () => {
  const config = loadConfig({ NODE_ENV: 'test', FIREBASE_PROJECT_ID: PROJECT, FIREBASE_AUTH_EMULATOR_HOST: HOST });
  const verifier = createFirebaseVerifier(config);
  let t: TestApp;
  beforeAll(async () => {
    t = await testApp({ auth: { ...fakeDeps(), firebase: verifier } });
  });
  afterAll(() => t.close());

  it('verifies an emulator phone token', async () => {
    const id = await verifier.verifyIdToken(await emulatorPhoneToken('+919811100001'));
    expect(id.phoneNumber).toBe('+919811100001');
    expect(Date.now() - id.authTime.getTime()).toBeLessThan(60_000);
    await expect(verifier.verifyIdToken('not-a-token')).rejects.toThrow();
  });

  it('signs in and deletes the account end to end', async () => {
    const idToken = await emulatorPhoneToken('+919811100002');
    const res = await request(t.app)
      .post('/v1/auth/firebase')
      .send({ idToken, deviceId: 'emu-dev', devicePlatform: 'android' });
    expect(res.status).toBe(200);
    expect(res.body.isNew).toBe(true);
    const del = await request(t.app)
      .delete('/v1/me')
      .set('Authorization', `Bearer ${res.body.accessToken}`)
      .send({ recentIdToken: await emulatorPhoneToken('+919811100002') });
    expect(del.status).toBe(204);
  });
});

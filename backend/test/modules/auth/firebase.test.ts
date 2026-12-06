import { afterEach, describe, expect, it, vi } from 'vitest';

const verifyIdToken = vi.fn();
const deleteUser = vi.fn(async () => {});
vi.mock('firebase-admin/auth', () => ({ getAuth: () => ({ verifyIdToken, deleteUser }) }));
const apps: { name: string }[] = [];
const initializeApp = vi.fn((_o: unknown, name: string) => {
  const a = { name };
  apps.push(a);
  return a;
});
vi.mock('firebase-admin/app', () => ({ getApps: () => apps, initializeApp }));

const { createFirebaseVerifier } = await import('../../../src/modules/auth/firebase.js');

afterEach(() => {
  delete process.env.FIREBASE_AUTH_EMULATOR_HOST;
});

describe('createFirebaseVerifier (firebase-admin mocked)', () => {
  it('maps the decoded token and reuses the app', async () => {
    verifyIdToken.mockResolvedValueOnce({ uid: 'u', phone_number: '+911', email: 'e@x.co', auth_time: 1_700_000_000 });
    const v = createFirebaseVerifier({ FIREBASE_PROJECT_ID: 'p', FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' });
    expect(process.env.FIREBASE_AUTH_EMULATOR_HOST).toBe('localhost:9099');
    expect(await v.verifyIdToken('t')).toEqual({
      uid: 'u',
      phoneNumber: '+911',
      email: 'e@x.co',
      authTime: new Date(1_700_000_000_000),
    });
    verifyIdToken.mockResolvedValueOnce({ uid: 'u2', auth_time: 1 });
    expect(await createFirebaseVerifier({ FIREBASE_PROJECT_ID: 'p', FIREBASE_AUTH_EMULATOR_HOST: undefined }).verifyIdToken('t')).toEqual({
      uid: 'u2',
      authTime: new Date(1000),
    });
    expect(initializeApp).toHaveBeenCalledTimes(1);
  });

  it('bad tokens rethrow, other errors become 503; deleteUser delegates', async () => {
    const v = createFirebaseVerifier({ FIREBASE_PROJECT_ID: 'p', FIREBASE_AUTH_EMULATOR_HOST: undefined });
    const bad = Object.assign(new Error('x'), { code: 'auth/id-token-expired' });
    verifyIdToken.mockRejectedValueOnce(bad);
    await expect(v.verifyIdToken('t')).rejects.toBe(bad);
    verifyIdToken.mockRejectedValueOnce(Object.assign(new Error('x'), { code: 'auth/internal-error' }));
    await expect(v.verifyIdToken('t')).rejects.toMatchObject({ status: 503 });
    verifyIdToken.mockRejectedValueOnce(new Error('network'));
    await expect(v.verifyIdToken('t')).rejects.toMatchObject({ status: 503 });
    await v.deleteUser('uid-1');
    expect(deleteUser).toHaveBeenCalledWith('uid-1');
  });

  it('503s when no project id is configured', async () => {
    const v = createFirebaseVerifier({ FIREBASE_PROJECT_ID: undefined, FIREBASE_AUTH_EMULATOR_HOST: undefined });
    await expect(v.verifyIdToken('t')).rejects.toMatchObject({ status: 503 });
    await expect(v.deleteUser('u')).rejects.toMatchObject({ status: 503 });
  });
});

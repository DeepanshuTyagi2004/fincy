import { describe, expect, it } from 'vitest';
import { loadConfig } from '../src/config.js';
import { PROD_ENV } from './support/prod-env.js';

const DEV = { NODE_ENV: 'development' };

describe('billing config', () => {
  it('allows sandbox purchases outside production only by default', () => {
    expect(loadConfig(DEV).STORE_ALLOW_SANDBOX).toBe(true);
    expect(loadConfig(PROD_ENV).STORE_ALLOW_SANDBOX).toBe(false);
    expect(loadConfig({ ...PROD_ENV, STORE_ALLOW_SANDBOX: 'false' }).STORE_ALLOW_SANDBOX).toBe(false);
    expect(loadConfig({ ...DEV, STORE_ALLOW_SANDBOX: 'true' }).STORE_ALLOW_SANDBOX).toBe(true);
    expect(loadConfig({ ...DEV, STORE_ALLOW_SANDBOX: 'false' }).STORE_ALLOW_SANDBOX).toBe(false);
  });

  it('reads the entitlement keys, RTDN settings and the Apple app id', () => {
    const c = loadConfig({
      ...DEV,
      ENTITLEMENT_PRIVATE_KEY: 'a\\nb',
      ENTITLEMENT_PUBLIC_KEY: 'c',
      GOOGLE_RTDN_AUDIENCE: 'https://x',
      GOOGLE_RTDN_SERVICE_ACCOUNT_EMAIL: 'p@x.iam.gserviceaccount.com',
      APPLE_APP_ID: '1234567890',
    });
    expect(c).toMatchObject({
      ENTITLEMENT_PRIVATE_KEY: 'a\nb',
      ENTITLEMENT_PUBLIC_KEY: 'c',
      GOOGLE_RTDN_AUDIENCE: 'https://x',
      APPLE_APP_ID: 1234567890,
    });
  });

  it('fails closed: sandbox purchases cannot be enabled in production', () => {
    expect(() =>
      loadConfig({ ...PROD_ENV, STORE_ALLOW_SANDBOX: 'true' }),
    ).toThrow(/^Invalid environment variables: STORE_ALLOW_SANDBOX$/);
  });

  it('rejects an invalid sandbox flag without printing it', () => {
    expect(() => loadConfig({ ...DEV, STORE_ALLOW_SANDBOX: 'maybe' })).toThrow(/^Invalid environment variables: STORE_ALLOW_SANDBOX$/);
  });

  it('takes a list of store reviewer user ids for production, empty by default', () => {
    expect(loadConfig(PROD_ENV).STORE_REVIEWER_USER_IDS).toEqual([]);
    expect(loadConfig({ ...PROD_ENV, STORE_REVIEWER_USER_IDS: '' }).STORE_REVIEWER_USER_IDS).toEqual([]);
    const a = '3f2b8c1e-0000-4000-8000-000000000001';
    const b = '3f2b8c1e-0000-4000-8000-00000000000A';
    expect(loadConfig({ ...PROD_ENV, STORE_REVIEWER_USER_IDS: ` ${a} , ${b}` }).STORE_REVIEWER_USER_IDS).toEqual([a, b.toLowerCase()]);
  });

  it('rejects a reviewer list that is not all ids, without printing it', () => {
    const a = '3f2b8c1e-0000-4000-8000-000000000001';
    for (const bad of ['nope', `${a},`, `${a};${a}`, '*']) {
      expect(() => loadConfig({ ...PROD_ENV, STORE_REVIEWER_USER_IDS: bad })).toThrow(/^Invalid environment variables: STORE_REVIEWER_USER_IDS$/);
    }
  });

});

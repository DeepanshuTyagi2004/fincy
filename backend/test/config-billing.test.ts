import { describe, expect, it } from 'vitest';
import { loadConfig } from '../src/config.js';

describe('billing config', () => {
  it('allows sandbox purchases outside production only by default', () => {
    expect(loadConfig({}).STORE_ALLOW_SANDBOX).toBe(true);
    const prod = {
      NODE_ENV: 'production',
      DATABASE_URL: 'postgres://u:p@h/db',
      JWT_PRIVATE_KEY: 'a',
      JWT_PUBLIC_KEY: 'b',
      REGISTRY_SALT: 's',
      REGISTRY_PEPPER: 'p'.repeat(32),
      BLOB_BUCKET: 'fincy-private',
      TRUST_PROXY_HOPS: '1',
    };
    expect(loadConfig(prod).STORE_ALLOW_SANDBOX).toBe(false);
    expect(loadConfig({ ...prod, STORE_ALLOW_SANDBOX: 'false' }).STORE_ALLOW_SANDBOX).toBe(false);
    expect(loadConfig({ STORE_ALLOW_SANDBOX: 'true' }).STORE_ALLOW_SANDBOX).toBe(true);
    expect(loadConfig({ STORE_ALLOW_SANDBOX: 'false' }).STORE_ALLOW_SANDBOX).toBe(false);
  });

  it('reads the entitlement keys, RTDN settings and the Apple app id', () => {
    const c = loadConfig({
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
      loadConfig({
        NODE_ENV: 'production',
        DATABASE_URL: 'postgres://u:p@h/db',
        JWT_PRIVATE_KEY: 'a',
        JWT_PUBLIC_KEY: 'b',
        REGISTRY_SALT: 's',
        REGISTRY_PEPPER: 'p'.repeat(32),
      BLOB_BUCKET: 'fincy-private',
      TRUST_PROXY_HOPS: '1',
        STORE_ALLOW_SANDBOX: 'true',
      }),
    ).toThrow(/^Invalid environment variables: STORE_ALLOW_SANDBOX$/);
  });

  it('rejects an invalid sandbox flag without printing it', () => {
    expect(() => loadConfig({ STORE_ALLOW_SANDBOX: 'maybe' })).toThrow(/^Invalid environment variables: STORE_ALLOW_SANDBOX$/);
  });
});

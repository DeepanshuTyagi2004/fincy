import { describe, expect, it } from 'vitest';
import { loadConfig } from '../src/config.js';
import { PROD_ENV } from './support/prod-env.js';

const DEV = { NODE_ENV: 'development' };

describe('loadConfig', () => {
  it('reads the optional Firebase service-account JSON; empty counts as unset', () => {
    expect(loadConfig({ ...DEV, FIREBASE_SERVICE_ACCOUNT_JSON: '{"a":1}' }).FIREBASE_SERVICE_ACCOUNT_JSON).toBe('{"a":1}');
    expect(loadConfig({ ...DEV, FIREBASE_SERVICE_ACCOUNT_JSON: '' }).FIREBASE_SERVICE_ACCOUNT_JSON).toBeUndefined();
  });

  it('treats an empty APPLE_APP_ID as unset', () => {
    expect(loadConfig({ ...DEV, APPLE_APP_ID: '' }).APPLE_APP_ID).toBeUndefined();
    expect(loadConfig({ ...DEV, APPLE_APP_ID: '123' }).APPLE_APP_ID).toBe(123);
  });

  it('treats an absent NODE_ENV as production: no dev defaults, no sandbox purchases', () => {
    const { NODE_ENV: _, ...noNodeEnv } = PROD_ENV;
    expect(loadConfig(noNodeEnv)).toMatchObject({ NODE_ENV: 'production', STORE_ALLOW_SANDBOX: false });
    expect(() => loadConfig({})).toThrow(/^Invalid environment variables: DATABASE_URL, /);
  });

  it.each(['FIREBASE_PROJECT_ID', 'GOOGLE_PLAY_PACKAGE_NAME', 'GOOGLE_PLAY_SERVICE_ACCOUNT_JSON', 'ENTITLEMENT_PRIVATE_KEY'])(
    'refuses to start in production without %s, naming it',
    (name) => {
      expect(() => loadConfig({ ...PROD_ENV, [name]: '' })).toThrow(new RegExp(`^Invalid environment variables: ${name}$`));
      expect(loadConfig({ ...DEV, [name]: '' })).toMatchObject({ NODE_ENV: 'development' });
    },
  );

  it('applies defaults', () => {
    const c = loadConfig(DEV);
    expect(c.NODE_ENV).toBe('development');
    expect(c.PORT).toBe(3000);
    expect(c.DATABASE_URL).toMatch(/^postgres:\/\//);
    expect(c.TRUST_PROXY_HOPS).toBe(0);
    expect(c.JWT_PRIVATE_KEY).toBeUndefined();
  });

  it('defaults the registry pepper outside production and rejects a short one', () => {
    expect(loadConfig(DEV).REGISTRY_PEPPER.length).toBeGreaterThanOrEqual(32);
    expect(() => loadConfig({ ...DEV, REGISTRY_PEPPER: 'short' })).toThrow(/REGISTRY_PEPPER$/);
  });

  it('rejects an invalid port without printing its value', () => {
    expect(() => loadConfig({ ...DEV, PORT: 'secret-value' })).toThrow(/^Invalid environment variables: PORT$/);
  });

  it('requires secrets in production', () => {
    expect(() => loadConfig({ NODE_ENV: 'production' })).toThrow(
      /^Invalid environment variables: DATABASE_URL, JWT_PRIVATE_KEY, JWT_PUBLIC_KEY, REGISTRY_SALT, REGISTRY_PEPPER, TRUST_PROXY_HOPS, BLOB_BUCKET, FIREBASE_PROJECT_ID, GOOGLE_PLAY_PACKAGE_NAME, GOOGLE_PLAY_SERVICE_ACCOUNT_JSON, ENTITLEMENT_PRIVATE_KEY$/,
    );
  });

  it('rejects the Firebase emulator in production', () => {
    expect(() =>
      loadConfig({ ...PROD_ENV, FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' }),
    ).toThrow(/^Invalid environment variables: FIREBASE_AUTH_EMULATOR_HOST$/);
    expect(loadConfig({ ...DEV, FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' }).FIREBASE_AUTH_EMULATOR_HOST).toBe('localhost:9099');
  });

  it('accepts a full production config and unescapes PEM newlines', () => {
    const c = loadConfig({
      ...PROD_ENV,
      NODE_ENV: 'production',
      DATABASE_URL: 'postgres://u:p@h/db',
      JWT_PRIVATE_KEY: 'a\\nb',
      JWT_PUBLIC_KEY: 'c\\nd',
      REGISTRY_SALT: 's',
      REGISTRY_PEPPER: 'p'.repeat(32),
      BLOB_BUCKET: 'fincy-private',
      FIREBASE_PROJECT_ID: 'fincy',
      GOOGLE_PLAY_PACKAGE_NAME: 'app.fincy',
      GOOGLE_PLAY_SERVICE_ACCOUNT_JSON: '{}',
      APPLE_BUNDLE_ID: 'app.fincy',
      APPLE_ISSUER_ID: 'i',
      APPLE_KEY_ID: 'k',
      APPLE_PRIVATE_KEY: 'p',
      TRUECALLER_CLIENT_ID: 't',
      TRUST_PROXY_HOPS: '1',
    });
    expect(c.JWT_PRIVATE_KEY).toBe('a\nb');
    expect(c.JWT_PUBLIC_KEY).toBe('c\nd');
    expect(c.FIREBASE_PROJECT_ID).toBe('fincy');
  });

  it('treats empty strings as unset', () => {
    expect(loadConfig({ ...DEV, FIREBASE_PROJECT_ID: '' }).FIREBASE_PROJECT_ID).toBeUndefined();
  });

  describe('TRUST_PROXY_HOPS', () => {
    const { TRUST_PROXY_HOPS: _, ...prod } = PROD_ENV;

    it('is required in production: unset or empty fails, an explicit value (even 0) passes', () => {
      expect(() => loadConfig(prod)).toThrow(/^Invalid environment variables: TRUST_PROXY_HOPS$/);
      expect(() => loadConfig({ ...prod, TRUST_PROXY_HOPS: '' })).toThrow(/TRUST_PROXY_HOPS$/);
      expect(loadConfig({ ...prod, TRUST_PROXY_HOPS: '1' }).TRUST_PROXY_HOPS).toBe(1);
      expect(loadConfig({ ...prod, TRUST_PROXY_HOPS: '0' }).TRUST_PROXY_HOPS).toBe(0);
    });

    it('defaults to 0 outside production and rejects bad values everywhere', () => {
      expect(loadConfig(DEV).TRUST_PROXY_HOPS).toBe(0);
      expect(loadConfig({ ...DEV, TRUST_PROXY_HOPS: '2' }).TRUST_PROXY_HOPS).toBe(2);
      for (const bad of ['abc', '-1', '11', '1.5']) {
        expect(() => loadConfig({ ...DEV, TRUST_PROXY_HOPS: bad })).toThrow(/^Invalid environment variables: TRUST_PROXY_HOPS$/);
      }
    });
  });
});

import { describe, expect, it } from 'vitest';
import { loadConfig } from '../src/config.js';

describe('loadConfig', () => {
  it('applies defaults', () => {
    const c = loadConfig({});
    expect(c.NODE_ENV).toBe('development');
    expect(c.PORT).toBe(3000);
    expect(c.DATABASE_URL).toMatch(/^postgres:\/\//);
    expect(c.TRUST_PROXY_HOPS).toBe(0);
    expect(c.JWT_PRIVATE_KEY).toBeUndefined();
  });

  it('defaults the registry pepper outside production and rejects a short one', () => {
    expect(loadConfig({}).REGISTRY_PEPPER.length).toBeGreaterThanOrEqual(32);
    expect(() => loadConfig({ REGISTRY_PEPPER: 'short' })).toThrow(/REGISTRY_PEPPER$/);
  });

  it('rejects an invalid port without printing its value', () => {
    expect(() => loadConfig({ PORT: 'secret-value' })).toThrow(/^Invalid environment variables: PORT$/);
  });

  it('requires secrets in production', () => {
    expect(() => loadConfig({ NODE_ENV: 'production' })).toThrow(
      /^Invalid environment variables: DATABASE_URL, JWT_PRIVATE_KEY, JWT_PUBLIC_KEY, REGISTRY_SALT, REGISTRY_PEPPER$/,
    );
  });

  it('rejects the Firebase emulator in production', () => {
    expect(() =>
      loadConfig({
        NODE_ENV: 'production',
        DATABASE_URL: 'postgres://u:p@h/db',
        JWT_PRIVATE_KEY: 'a',
        JWT_PUBLIC_KEY: 'b',
        REGISTRY_SALT: 's',
        REGISTRY_PEPPER: 'p'.repeat(32),
        FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099',
      }),
    ).toThrow(/^Invalid environment variables: FIREBASE_AUTH_EMULATOR_HOST$/);
    expect(loadConfig({ FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' }).FIREBASE_AUTH_EMULATOR_HOST).toBe('localhost:9099');
  });

  it('accepts a full production config and unescapes PEM newlines', () => {
    const c = loadConfig({
      NODE_ENV: 'production',
      DATABASE_URL: 'postgres://u:p@h/db',
      JWT_PRIVATE_KEY: 'a\\nb',
      JWT_PUBLIC_KEY: 'c\\nd',
      REGISTRY_SALT: 's',
      REGISTRY_PEPPER: 'p'.repeat(32),
      FIREBASE_PROJECT_ID: 'fincy',
      GOOGLE_PLAY_PACKAGE_NAME: 'app.fincy',
      GOOGLE_PLAY_SERVICE_ACCOUNT_JSON: '{}',
      APPLE_BUNDLE_ID: 'app.fincy',
      APPLE_ISSUER_ID: 'i',
      APPLE_KEY_ID: 'k',
      APPLE_PRIVATE_KEY: 'p',
      TRUECALLER_CLIENT_ID: 't',
    });
    expect(c.JWT_PRIVATE_KEY).toBe('a\nb');
    expect(c.JWT_PUBLIC_KEY).toBe('c\nd');
    expect(c.FIREBASE_PROJECT_ID).toBe('fincy');
  });

  it('treats empty strings as unset', () => {
    expect(loadConfig({ FIREBASE_PROJECT_ID: '' }).FIREBASE_PROJECT_ID).toBeUndefined();
  });
});

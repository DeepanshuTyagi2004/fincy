import { readFileSync, readdirSync } from 'node:fs';
import { AppStoreServerAPIClient, Environment, SignedDataVerifier } from '@apple/app-store-server-library';
import type { Config } from '../../../config.js';
import { appleEnvironments, createAppleVerifierFrom, type AppleSide } from '../apple-flow.js';
import { StoreError, type AppleVerifier } from '../store.js';

const ROOTS_DIR = new URL('../../../../certs/apple/', import.meta.url);

/** SDK construction only; environment choice and all error handling are in `apple-flow.ts` (tested). */
export function createAppleVerifier(config: Config): AppleVerifier {
  let sides: AppleSide[] | undefined;
  return createAppleVerifierFrom(() => {
    if (sides !== undefined) return sides;
    const { APPLE_BUNDLE_ID: bundleId, APPLE_ISSUER_ID: issuerId, APPLE_KEY_ID: keyId, APPLE_PRIVATE_KEY: key } = config;
    if (bundleId === undefined || issuerId === undefined || keyId === undefined || key === undefined) {
      throw new StoreError('unavailable');
    }
    const roots = readdirSync(ROOTS_DIR).map((name) => readFileSync(new URL(name, ROOTS_DIR)));
    const environments = appleEnvironments({
      appId: config.APPLE_APP_ID,
      allowSandbox: config.STORE_ALLOW_SANDBOX,
      reviewers: config.STORE_REVIEWER_USER_IDS,
    });
    sides = environments.map((name) => {
      const env = name === 'production' ? Environment.PRODUCTION : Environment.SANDBOX;
      return {
        verifier: new SignedDataVerifier(roots, true, env, bundleId, config.APPLE_APP_ID),
        api: new AppStoreServerAPIClient(key, keyId, issuerId, bundleId, env),
      };
    });
    return sides;
  });
}

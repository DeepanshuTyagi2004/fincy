import { readFileSync, readdirSync } from 'node:fs';
import {
  APIException,
  AppStoreServerAPIClient,
  Environment,
  SignedDataVerifier,
  VerificationException,
  VerificationStatus,
} from '@apple/app-store-server-library';
import type { Config } from '../../../config.js';
import { mapAppleSubscription } from '../apple-mapping.js';
import { StoreError, type AppleVerifier } from '../store.js';

const ROOTS_DIR = new URL('../../../../certs/apple/', import.meta.url);

interface Side {
  env: Environment;
  verifier: SignedDataVerifier;
  api: AppStoreServerAPIClient;
}

/**
 * Real App Store client (SignedDataVerifier + AppStoreServerAPIClient), production
 * first, sandbox only when `STORE_ALLOW_SANDBOX`. Thin glue over the official
 * library, mapping lives in `apple-mapping.ts` (tested). Excluded from coverage
 * (needs Apple's servers and real keys).
 */
export function createAppleVerifier(config: Config): AppleVerifier {
  let sides: Side[] | undefined;
  const build = (): Side[] => {
    const { APPLE_BUNDLE_ID: bundleId, APPLE_ISSUER_ID: issuerId, APPLE_KEY_ID: keyId, APPLE_PRIVATE_KEY: key } = config;
    if (bundleId === undefined || issuerId === undefined || keyId === undefined || key === undefined) {
      throw new StoreError('unavailable');
    }
    const roots = readdirSync(ROOTS_DIR).map((name) => readFileSync(new URL(name, ROOTS_DIR)));
    const make = (env: Environment): Side => ({
      env,
      verifier: new SignedDataVerifier(roots, true, env, bundleId, config.APPLE_APP_ID),
      api: new AppStoreServerAPIClient(key, keyId, issuerId, bundleId, env),
    });
    const list = config.APPLE_APP_ID === undefined ? [] : [make(Environment.PRODUCTION)];
    if (config.STORE_ALLOW_SANDBOX) list.push(make(Environment.SANDBOX));
    return list;
  };
  const all = () => (sides ??= build());

  /** Runs `attempt` per environment until one accepts; wrong-environment and not-found answers move on. */
  const firstEnv = async <T>(attempt: (s: Side) => Promise<T>): Promise<T> => {
    const list = all();
    if (list.length === 0) throw new StoreError('unavailable');
    for (const side of list) {
      try {
        return await attempt(side);
      } catch (err) {
        if (err instanceof VerificationException && err.status === VerificationStatus.INVALID_ENVIRONMENT) continue;
        if (err instanceof APIException && err.httpStatusCode === 404) continue;
        if (err instanceof StoreError) throw err;
        const retryable = err instanceof VerificationException && err.status === VerificationStatus.RETRYABLE_VERIFICATION_FAILURE;
        throw new StoreError(err instanceof VerificationException && !retryable ? 'invalid' : 'unavailable');
      }
    }
    throw new StoreError('invalid');
  };

  const snapshotOn = async (side: Side, originalTransactionId: string) => {
    const status = await side.api.getAllSubscriptionStatuses(originalTransactionId);
    const item = status.data
      ?.flatMap((group) => group.lastTransactions ?? [])
      .find((last) => last.originalTransactionId === originalTransactionId);
    if (item?.signedTransactionInfo === undefined) throw new StoreError('invalid');
    const tx = await side.verifier.verifyAndDecodeTransaction(item.signedTransactionInfo);
    const renewal =
      item.signedRenewalInfo === undefined ? undefined : await side.verifier.verifyAndDecodeRenewalInfo(item.signedRenewalInfo);
    return mapAppleSubscription(tx, renewal, item.status);
  };

  return {
    verifyTransaction: (jws) =>
      firstEnv(async (side) => {
        const tx = await side.verifier.verifyAndDecodeTransaction(jws);
        if (tx.originalTransactionId === undefined) throw new StoreError('invalid');
        // Confirm with Apple's server; the client's JWS alone is not enough.
        return snapshotOn(side, tx.originalTransactionId);
      }),
    getSnapshot: (id) => firstEnv((side) => snapshotOn(side, id)),
    verifyNotification: (signedPayload) =>
      firstEnv(async (side) => {
        const note = await side.verifier.verifyAndDecodeNotification(signedPayload);
        const inner = note.data?.signedTransactionInfo;
        const tx = inner === undefined ? undefined : await side.verifier.verifyAndDecodeTransaction(inner);
        return {
          uuid: note.notificationUUID ?? '',
          type: String(note.notificationType),
          originalTransactionId: tx?.originalTransactionId ?? null,
        };
      }),
  };
}

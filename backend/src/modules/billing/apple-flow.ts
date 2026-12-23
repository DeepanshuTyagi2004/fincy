import {
  APIException,
  VerificationException,
  VerificationStatus,
  type AppStoreServerAPIClient,
  type SignedDataVerifier,
} from '@apple/app-store-server-library';
import { mapAppleSubscription } from './apple-mapping.js';
import { StoreError, type AppleVerifier } from './store.js';

/** One Apple environment: the SDK verifier and API client for it. Injected, so the logic below is testable. */
export interface AppleSide {
  verifier: Pick<
    SignedDataVerifier,
    'verifyAndDecodeTransaction' | 'verifyAndDecodeRenewalInfo' | 'verifyAndDecodeNotification'
  >;
  api: Pick<AppStoreServerAPIClient, 'getAllSubscriptionStatuses'>;
}

/**
 * Environments we accept, production first. Production needs the numeric app id
 * (Apple requires it); sandbox when allowed for everyone, or when there are store
 * reviewers, whose accounts alone may then use it (`service.ts` refuses the rest).
 */
export function appleEnvironments(c: {
  appId: number | undefined;
  allowSandbox: boolean;
  reviewers: readonly string[];
}): ('production' | 'sandbox')[] {
  const list: ('production' | 'sandbox')[] = [];
  if (c.appId !== undefined) list.push('production');
  if (c.allowSandbox || c.reviewers.length > 0) list.push('sandbox');
  return list;
}

/** Real verifier logic over injected sides (production first). */
export function createAppleVerifierFrom(sides: () => AppleSide[]): AppleVerifier {
  /** Runs `attempt` per environment until one accepts; wrong-environment and not-found answers move on. */
  const firstEnv = async <T>(attempt: (side: AppleSide) => Promise<T>): Promise<T> => {
    const list = sides();
    if (list.length === 0) throw new StoreError('unavailable');
    for (const side of list) {
      try {
        return await attempt(side);
      } catch (err) {
        if (err instanceof VerificationException && err.status === VerificationStatus.INVALID_ENVIRONMENT) continue;
        if (err instanceof APIException && err.httpStatusCode === 404) continue;
        throw classify(err);
      }
    }
    throw new StoreError('invalid');
  };

  const snapshotOn = async (side: AppleSide, originalTransactionId: string) => {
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
        // No UUID, nothing to dedupe on: reject rather than merge such messages into one.
        if (note.notificationUUID === undefined || note.notificationUUID === '') throw new StoreError('invalid');
        const inner = note.data?.signedTransactionInfo;
        const tx = inner === undefined ? undefined : await side.verifier.verifyAndDecodeTransaction(inner);
        return {
          uuid: note.notificationUUID,
          type: String(note.notificationType),
          originalTransactionId: tx?.originalTransactionId ?? null,
          eventTime: note.signedDate === undefined ? null : new Date(note.signedDate),
        };
      }),
  };
}

/**
 * Bad signature or identity: `invalid`. A transient verification failure, an API
 * error from Apple (4xx on our side too), or anything else: `unavailable`, except
 * a 400 from the API which means the transaction id is malformed (`invalid`).
 */
function classify(err: unknown): StoreError {
  if (err instanceof StoreError) return err;
  if (err instanceof VerificationException) {
    return new StoreError(err.status === VerificationStatus.RETRYABLE_VERIFICATION_FAILURE ? 'unavailable' : 'invalid');
  }
  if (err instanceof APIException && err.httpStatusCode === 400) return new StoreError('invalid');
  return new StoreError('unavailable');
}

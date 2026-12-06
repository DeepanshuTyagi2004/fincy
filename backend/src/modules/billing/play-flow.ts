import type { androidpublisher_v3 } from '@googleapis/androidpublisher';
import { mapGoogleSubscription } from './google-mapping.js';
import { StoreError, type PlayVerifier } from './store.js';

/** HTTP statuses where Google says the token or product is not valid. */
const INVALID = new Set([400, 404, 410]);

/** The two SDK calls we need, injected. */
export interface PlayApi {
  get(token: string): Promise<androidpublisher_v3.Schema$SubscriptionPurchaseV2>;
  acknowledge(productId: string, token: string): Promise<void>;
  cancel(token: string): Promise<void>;
}

/** Google errors: a rejected token or product is `invalid`; anything else is `unavailable`. */
export function classifyPlayError(err: unknown): StoreError {
  if (err instanceof StoreError) return err;
  const e = err as { status?: number | string; code?: number | string };
  const status = Number(e.status ?? e.code);
  return new StoreError(INVALID.has(status) ? 'invalid' : 'unavailable');
}

/** Verifier logic over an injected API (the API is built lazily and may throw `unavailable`). */
export function createPlayVerifierFrom(api: () => PlayApi): PlayVerifier {
  const wrap = async <T>(call: () => Promise<T>): Promise<T> => {
    try {
      return await call();
    } catch (err) {
      throw classifyPlayError(err);
    }
  };
  return {
    getSubscription: (token) => wrap(async () => mapGoogleSubscription(await api().get(token))),
    acknowledge: (productId, token) => wrap(() => api().acknowledge(productId, token)),
    cancelSubscription: (token) => wrap(() => api().cancel(token)),
  };
}

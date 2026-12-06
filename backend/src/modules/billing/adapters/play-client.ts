import { androidpublisher } from '@googleapis/androidpublisher';
import { GoogleAuth } from 'google-auth-library';
import type { Config } from '../../../config.js';
import { mapGoogleSubscription } from '../google-mapping.js';
import { StoreError, type PlayVerifier } from '../store.js';

/** HTTP statuses where Google says the token or product is not valid. */
const INVALID = new Set([400, 404, 410]);

/**
 * Real Google Play client. Thin on purpose: all mapping is in `google-mapping.ts`
 * (tested). Not covered by unit tests (needs the network); excluded from coverage.
 */
export function createPlayVerifier(config: Config): PlayVerifier {
  const packageName = config.GOOGLE_PLAY_PACKAGE_NAME;
  const credentials = config.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON;
  let client: ReturnType<typeof androidpublisher> | undefined;
  const api = () => {
    if (packageName === undefined || credentials === undefined) throw new StoreError('unavailable');
    client ??= androidpublisher({
      version: 'v3',
      auth: new GoogleAuth({
        credentials: JSON.parse(credentials),
        scopes: ['https://www.googleapis.com/auth/androidpublisher'],
      }),
    });
    return { client, packageName };
  };
  const wrap = async <T>(call: () => Promise<T>): Promise<T> => {
    try {
      return await call();
    } catch (err) {
      if (err instanceof StoreError) throw err;
      const status = (err as { status?: number; code?: number }).status ?? (err as { code?: number }).code;
      throw new StoreError(status !== undefined && INVALID.has(Number(status)) ? 'invalid' : 'unavailable');
    }
  };
  return {
    getSubscription: (token) =>
      wrap(async () => {
        const { client, packageName } = api();
        const res = await client.purchases.subscriptionsv2.get({ packageName, token });
        return mapGoogleSubscription(res.data);
      }),
    acknowledge: (productId, token) =>
      wrap(async () => {
        const { client, packageName } = api();
        await client.purchases.subscriptions.acknowledge({ packageName, subscriptionId: productId, token, requestBody: {} });
      }),
  };
}

import { androidpublisher } from '@googleapis/androidpublisher';
import { GoogleAuth } from 'google-auth-library';
import type { Config } from '../../../config.js';
import { createPlayVerifierFrom, type PlayApi } from '../play-flow.js';
import { StoreError, type PlayVerifier } from '../store.js';

/** SDK construction and the raw calls only; all decisions are in `play-flow.ts` (tested). */
export function createPlayVerifier(config: Config): PlayVerifier {
  const packageName = config.GOOGLE_PLAY_PACKAGE_NAME;
  const credentials = config.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON;
  let api: PlayApi | undefined;
  return createPlayVerifierFrom(() => {
    if (api !== undefined) return api;
    if (packageName === undefined || credentials === undefined) throw new StoreError('unavailable');
    const client = androidpublisher({
      version: 'v3',
      auth: new GoogleAuth({
        credentials: JSON.parse(credentials),
        scopes: ['https://www.googleapis.com/auth/androidpublisher'],
      }),
    });
    api = {
      get: async (token) => (await client.purchases.subscriptionsv2.get({ packageName, token })).data,
      acknowledge: async (productId, token) => {
        await client.purchases.subscriptions.acknowledge({ packageName, subscriptionId: productId, token, requestBody: {} });
      },
      cancel: async (token) => {
        await client.purchases.subscriptionsv2.cancel({
          packageName,
          token,
          requestBody: { cancellationContext: { cancellationType: 'USER_REQUESTED_STOP_RENEWALS' } },
        });
      },
    };
    return api;
  });
}

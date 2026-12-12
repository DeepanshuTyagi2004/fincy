import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getMessaging, type BatchResponse, type MulticastMessage } from 'firebase-admin/messaging';
import type { Config } from '../../config.js';
import type { PushPort } from './push.service.js';

const APP_NAME = 'fincy-push';
/** FCM accepts at most 500 tokens per multicast call. */
export const FCM_BATCH = 500;
const DEAD_TOKEN_CODES = new Set(['messaging/registration-token-not-registered', 'messaging/invalid-registration-token']);

export interface MulticastSender {
  sendEachForMulticast(message: MulticastMessage): Promise<BatchResponse>;
}

/**
 * FCM adapter. Android gets high priority on the `splits` channel. A token with a "not registered" or
 * "invalid" error is reported back so it gets deleted; any other per-token error is dropped (the next
 * event tries again). A failure of the whole call throws, so the job retries.
 */
export function createFcmPush(messaging: MulticastSender): PushPort {
  return {
    async send(tokens, msg) {
      const invalidTokens: string[] = [];
      for (let i = 0; i < tokens.length; i += FCM_BATCH) {
        const batch = tokens.slice(i, i + FCM_BATCH);
        const res = await messaging.sendEachForMulticast({
          tokens: batch,
          notification: { title: msg.title, body: msg.body },
          data: msg.data,
          android: { priority: 'high', notification: { channelId: 'splits' } },
        });
        res.responses.forEach((r, n) => {
          if (!r.success && DEAD_TOKEN_CODES.has(r.error?.code as string)) invalidTokens.push(batch[n]!);
        });
      }
      return { invalidTokens };
    },
  };
}

/** The real port. Without a Firebase project there is nowhere to send, so it does nothing. */
export function createFirebasePush(config: Pick<Config, 'FIREBASE_PROJECT_ID' | 'FIREBASE_SERVICE_ACCOUNT_JSON'>): PushPort {
  const { FIREBASE_PROJECT_ID: projectId, FIREBASE_SERVICE_ACCOUNT_JSON: serviceAccount } = config;
  if (projectId === undefined) return { send: async () => ({ invalidTokens: [] }) };
  const options = serviceAccount === undefined ? { projectId } : { projectId, credential: cert(JSON.parse(serviceAccount)) };
  const app = getApps().find((a) => a.name === APP_NAME) ?? initializeApp(options, APP_NAME);
  return createFcmPush(getMessaging(app));
}

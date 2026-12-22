import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import type { Config } from '../../config.js';
import { HttpError } from '../../http/errors.js';

export interface FirebaseIdentity {
  uid: string;
  phoneNumber?: string;
  email?: string;
  /** The providers' own user ids (`google.com:<sub>`, `apple.com:<sub>`): unlike `uid`, they survive a re-created Firebase account. */
  providerIds?: string[];
  authTime: Date;
}

export interface FirebaseAdmin {
  /** Throws when the token is invalid, expired or for another project; 503 `HttpError` when Firebase is unreachable. */
  verifyIdToken(token: string): Promise<FirebaseIdentity>;
  /** Removes the Firebase account (best effort, after our own deletion). */
  deleteUser(uid: string): Promise<void>;
}

/** Older name. */
export type FirebaseVerifier = FirebaseAdmin;

const APP_NAME = 'fincy-auth';

/** Real verifier (firebase-admin). With `FIREBASE_AUTH_EMULATOR_HOST` it accepts emulator tokens. */
export function createFirebaseVerifier(
  config: Pick<Config, 'FIREBASE_PROJECT_ID' | 'FIREBASE_AUTH_EMULATOR_HOST'> & Partial<Pick<Config, 'FIREBASE_SERVICE_ACCOUNT_JSON'>>,
): FirebaseAdmin {
  const { FIREBASE_PROJECT_ID: projectId, FIREBASE_AUTH_EMULATOR_HOST: emulatorHost, FIREBASE_SERVICE_ACCOUNT_JSON: serviceAccount } = config;
  if (projectId === undefined) {
    const unavailable = async () => {
      throw new HttpError(503, 'provider_unavailable');
    };
    return { verifyIdToken: unavailable, deleteUser: unavailable };
  }
  if (emulatorHost !== undefined) process.env.FIREBASE_AUTH_EMULATOR_HOST = emulatorHost;
  const app = getApps().find((a) => a.name === APP_NAME) ?? initializeApp(
      serviceAccount === undefined ? { projectId } : { projectId, credential: cert(JSON.parse(serviceAccount)) },
      APP_NAME,
    );
  return {
    async verifyIdToken(token) {
      let decoded;
      try {
        decoded = await getAuth(app).verifyIdToken(token);
      } catch (err) {
        // `auth/*` errors mean a bad token; anything else (network, internal) is an outage.
        const code = (err as { code?: unknown }).code;
        if (typeof code === 'string' && code.startsWith('auth/') && code !== 'auth/internal-error') throw err;
        throw new HttpError(503, 'provider_unavailable');
      }
      const identities: Record<string, unknown[] | undefined> = decoded.firebase?.identities ?? {};
      const providerIds = ['google.com', 'apple.com'].flatMap((provider) =>
        (identities[provider] ?? []).map((id) => `${provider}:${id}`),
      );
      return {
        uid: decoded.uid,
        ...(providerIds.length > 0 ? { providerIds } : {}),
        ...(decoded.phone_number ? { phoneNumber: decoded.phone_number as string } : {}),
        ...(decoded.email ? { email: decoded.email } : {}),
        authTime: new Date(decoded.auth_time * 1000),
      };
    },
    deleteUser: (uid) => getAuth(app).deleteUser(uid),
  };
}

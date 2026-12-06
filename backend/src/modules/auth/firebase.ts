import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import type { Config } from '../../config.js';
import { HttpError } from '../../http/errors.js';

export interface FirebaseIdentity {
  uid: string;
  phoneNumber?: string;
  email?: string;
  authTime: Date;
}

export interface FirebaseVerifier {
  /** Throws when the token is invalid, expired or for another project. */
  verifyIdToken(token: string): Promise<FirebaseIdentity>;
}

const APP_NAME = 'fincy-auth';

/** Real verifier (firebase-admin). With `FIREBASE_AUTH_EMULATOR_HOST` it accepts emulator tokens. */
export function createFirebaseVerifier(
  config: Pick<Config, 'FIREBASE_PROJECT_ID' | 'FIREBASE_AUTH_EMULATOR_HOST'>,
): FirebaseVerifier {
  const { FIREBASE_PROJECT_ID: projectId, FIREBASE_AUTH_EMULATOR_HOST: emulatorHost } = config;
  if (projectId === undefined) {
    return {
      verifyIdToken: async () => {
        throw new HttpError(503, 'provider_unavailable');
      },
    };
  }
  if (emulatorHost !== undefined) process.env.FIREBASE_AUTH_EMULATOR_HOST = emulatorHost;
  const app = getApps().find((a) => a.name === APP_NAME) ?? initializeApp({ projectId }, APP_NAME);
  return {
    async verifyIdToken(token) {
      const decoded = await getAuth(app).verifyIdToken(token);
      return {
        uid: decoded.uid,
        ...(decoded.phone_number ? { phoneNumber: decoded.phone_number as string } : {}),
        ...(decoded.email ? { email: decoded.email } : {}),
        authTime: new Date(decoded.auth_time * 1000),
      };
    },
  };
}

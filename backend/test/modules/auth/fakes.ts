import type { AuthDeps } from '../../../src/modules/auth/auth.routes.js';
import type { FirebaseIdentity } from '../../../src/modules/auth/firebase.js';

/** Token format for the fake Firebase verifier: `fake:<json>`; anything else is invalid. */
export const fbToken = (id: { uid: string; phoneNumber?: string; email?: string; authAgeSec?: number; providerIds?: string[] }) =>
  `fake:${JSON.stringify(id)}`;

/** Uids passed to the fake `deleteUser`; a uid starting with `fail` rejects. */
export const deletedUids: string[] = [];

export function fakeDeps(over: Partial<AuthDeps> = {}): AuthDeps {
  return {
    firebase: {
      async deleteUser(uid) {
        if (uid.startsWith('fail')) throw new Error('firebase down');
        deletedUids.push(uid);
      },
      async verifyIdToken(token): Promise<FirebaseIdentity> {
        if (!token.startsWith('fake:')) throw new Error('bad token');
        const j = JSON.parse(token.slice(5));
        return {
          uid: j.uid,
          ...(j.phoneNumber ? { phoneNumber: j.phoneNumber } : {}),
          ...(j.email ? { email: j.email } : {}),
          ...(j.providerIds ? { providerIds: j.providerIds } : {}),
          authTime: new Date(Date.now() - (j.authAgeSec ?? 10) * 1000),
        };
      },
    },
    truecaller: {
      async verifyCode({ authorizationCode }) {
        if (!authorizationCode.startsWith('tc:')) throw new Error('bad code');
        return { phoneNumber: authorizationCode.slice(3), subject: `sub-${authorizationCode.slice(3)}` };
      },
    },
    limits: { ipPerMin: 1000, refreshIpPerMin: 1000, devicePerMin: 1000, phonePerHour: 1000 },
    ...over,
  };
}

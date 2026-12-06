import { OAuth2Client } from 'google-auth-library';
import type { OidcVerifier } from '../store.js';

const client = new OAuth2Client();

/** Verifies a Google-signed OIDC token (signature, expiry, audience). Excluded from coverage (fetches Google certs). */
export const verifyGoogleOidc: OidcVerifier = async (bearer, audience) => {
  const ticket = await client.verifyIdToken({ idToken: bearer, audience });
  const payload = ticket.getPayload();
  return { email: payload?.email ?? null, emailVerified: payload?.email_verified === true };
};

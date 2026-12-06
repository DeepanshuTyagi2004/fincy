import { OAuth2Client } from 'google-auth-library';
import { claimsFromPayload } from '../oidc-claims.js';
import type { OidcVerifier } from '../store.js';

const client = new OAuth2Client();

/** SDK call only (fetches Google certs; signature, expiry, audience). Claim mapping is in `oidc-claims.ts`. */
export const verifyGoogleOidc: OidcVerifier = async (bearer, audience) => {
  const ticket = await client.verifyIdToken({ idToken: bearer, audience });
  return claimsFromPayload(ticket.getPayload());
};

/** Claims we check from a verified Google ID token payload. */
export function claimsFromPayload(payload: { email?: string; email_verified?: boolean } | undefined): {
  email: string | null;
  emailVerified: boolean;
} {
  return { email: payload?.email ?? null, emailVerified: payload?.email_verified === true };
}

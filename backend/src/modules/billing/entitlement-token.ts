import { SignJWT, importPKCS8, importSPKI, jwtVerify, type CryptoKey } from 'jose';
import type { Config } from '../../config.js';
import type { EntitlementSource } from './states.js';

export const ENTITLEMENT_TOKEN_TYP = 'fincy-ent+jwt';
export const ENTITLEMENT_TOKEN_ISSUER = 'fincy';
export const ENTITLEMENT_TOKEN_AUDIENCE = 'fincy-entitlement';
export const ENTITLEMENT_TOKEN_TTL_SEC = 24 * 3600;

export interface EntitlementClaims {
  sub: string;
  /** The device the token is bound to (SECURITY section 5 claim `dev`). */
  dev: string;
  premium: boolean;
  source: EntitlementSource | null;
}

const keyCache = new Map<string, CryptoKey>();

async function cached(pem: string, load: () => Promise<CryptoKey>): Promise<CryptoKey> {
  let key = keyCache.get(pem);
  if (key === undefined) {
    key = await load();
    keyCache.set(pem, key);
  }
  return key;
}

/** Ed25519 JWS valid for 24 hours, never beyond `validUntil` (the entitlement end). The app adds its own 72 hour offline grace. Throws if the key is not configured. */
export async function signEntitlementToken(
  config: Pick<Config, 'ENTITLEMENT_PRIVATE_KEY'>,
  claims: EntitlementClaims,
  now: Date,
  validUntil: Date,
): Promise<{ token: string; expiresAt: Date }> {
  const pem = config.ENTITLEMENT_PRIVATE_KEY;
  if (pem === undefined) throw new Error('ENTITLEMENT_PRIVATE_KEY is not configured');
  const key = await cached(pem, () => importPKCS8(pem, 'EdDSA'));
  const exp = Math.min(Math.floor(now.getTime() / 1000) + ENTITLEMENT_TOKEN_TTL_SEC, Math.floor(validUntil.getTime() / 1000));
  const token = await new SignJWT({ dev: claims.dev, premium: claims.premium, source: claims.source })
    .setProtectedHeader({ alg: 'EdDSA', typ: ENTITLEMENT_TOKEN_TYP })
    .setSubject(claims.sub)
    .setIssuer(ENTITLEMENT_TOKEN_ISSUER)
    .setAudience(ENTITLEMENT_TOKEN_AUDIENCE)
    .setIssuedAt(Math.floor(now.getTime() / 1000))
    .setExpirationTime(exp)
    .sign(key);
  return { token, expiresAt: new Date(exp * 1000) };
}

/** Verifies signature, `typ`, issuer, audience and expiry. Used by tests and any server-side check. */
export async function verifyEntitlementToken(
  config: Pick<Config, 'ENTITLEMENT_PUBLIC_KEY'>,
  token: string,
  currentDate: Date = new Date(),
): Promise<EntitlementClaims> {
  const pem = config.ENTITLEMENT_PUBLIC_KEY;
  if (pem === undefined) throw new Error('ENTITLEMENT_PUBLIC_KEY is not configured');
  const key = await cached(pem, () => importSPKI(pem, 'EdDSA'));
  const { payload } = await jwtVerify(token, key, {
    algorithms: ['EdDSA'],
    typ: ENTITLEMENT_TOKEN_TYP,
    issuer: ENTITLEMENT_TOKEN_ISSUER,
    audience: ENTITLEMENT_TOKEN_AUDIENCE,
    requiredClaims: ['sub', 'exp'],
    currentDate,
  });
  return payload as unknown as EntitlementClaims;
}

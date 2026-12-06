import { SignJWT, importPKCS8, importSPKI, jwtVerify, type CryptoKey } from 'jose';
import type { Config } from '../config.js';

export const ACCESS_TOKEN_ISSUER = 'fincy';
export const ACCESS_TOKEN_AUDIENCE = 'fincy-api';
export const ACCESS_TOKEN_TYP = 'at+jwt';
export const ACCESS_TOKEN_TTL_SEC = 900;

const keyCache = new Map<string, CryptoKey>();

async function cached(pem: string, load: () => Promise<CryptoKey>): Promise<CryptoKey> {
  let key = keyCache.get(pem);
  if (key === undefined) {
    key = await load();
    keyCache.set(pem, key);
  }
  return key;
}

/** Signs an Ed25519 access JWT for `userId`. `ttlSec` is negative in tests only. */
export async function signAccessToken(
  config: Pick<Config, 'JWT_PRIVATE_KEY'>,
  userId: string,
  ttlSec = ACCESS_TOKEN_TTL_SEC,
): Promise<string> {
  const pem = config.JWT_PRIVATE_KEY;
  if (pem === undefined) throw new Error('JWT_PRIVATE_KEY is not configured');
  const key = await cached(pem, () => importPKCS8(pem, 'EdDSA'));
  return new SignJWT({})
    .setProtectedHeader({ alg: 'EdDSA', typ: ACCESS_TOKEN_TYP })
    .setSubject(userId)
    .setIssuer(ACCESS_TOKEN_ISSUER)
    .setAudience(ACCESS_TOKEN_AUDIENCE)
    .setIssuedAt()
    .setExpirationTime(Math.floor(Date.now() / 1000) + ttlSec)
    .sign(key);
}

/** Returns the user id (`sub`) or throws. Callers must not leak the reason. */
export async function verifyAccessToken(config: Pick<Config, 'JWT_PUBLIC_KEY'>, token: string): Promise<string> {
  const pem = config.JWT_PUBLIC_KEY;
  if (pem === undefined) throw new Error('JWT_PUBLIC_KEY is not configured');
  const key = await cached(pem, () => importSPKI(pem, 'EdDSA'));
  const { payload } = await jwtVerify(token, key, {
    algorithms: ['EdDSA'],
    typ: ACCESS_TOKEN_TYP,
    issuer: ACCESS_TOKEN_ISSUER,
    audience: ACCESS_TOKEN_AUDIENCE,
    requiredClaims: ['sub', 'exp'],
  });
  return payload.sub as string;
}

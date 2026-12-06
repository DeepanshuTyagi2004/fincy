import { createHash, createHmac } from 'node:crypto';

/** Lower-case, trimmed UPI id (for example `Shop@OKBank ` -> `shop@okbank`). */
export function normaliseUpiId(upiId: string): string {
  return upiId.trim().toLowerCase();
}

/**
 * Registry key: SHA-256 hex of `salt + normaliseUpiId(upiId)` (UTF-8).
 * Clients compute this; the server only ever sees the hash.
 */
export function hashUpiId(salt: string, upiId: string): string {
  return createHash('sha256').update(salt + normaliseUpiId(upiId), 'utf8').digest('hex');
}

/** 64 lowercase hex characters. */
export const UPI_HASH_PATTERN = /^[0-9a-f]{64}$/;

/**
 * Key actually stored and queried: HMAC-SHA256(pepper, clientHash) hex. The
 * pepper is a server-only secret, so a database dump alone cannot be matched
 * against guessed UPI ids (the client salt ships in the app and is public).
 */
export function storageKey(pepper: string, clientHash: string): string {
  return createHmac('sha256', pepper).update(clientHash, 'utf8').digest('hex');
}

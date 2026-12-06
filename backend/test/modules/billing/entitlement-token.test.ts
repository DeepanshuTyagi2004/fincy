import { SignJWT, importPKCS8 } from 'jose';
import { describe, expect, it } from 'vitest';
import { signAccessToken } from '../../../src/http/access-token.js';
import {
  ENTITLEMENT_TOKEN_TTL_SEC,
  signEntitlementToken,
  verifyEntitlementToken,
} from '../../../src/modules/billing/entitlement-token.js';
import { generateTestKeys } from '../../support/keys.js';

const NOW = new Date('2026-12-06T12:00:00Z');
const FAR = new Date('2030-01-01T00:00:00Z');

describe('entitlement token', () => {
  it('signs a 24 hour Ed25519 JWS with the contract claims', async () => {
    const k = await generateTestKeys();
    const { token, expiresAt } = await signEntitlementToken(
      { ENTITLEMENT_PRIVATE_KEY: k.privateKey },
      { sub: 'u1', deviceId: 'd1', premium: true, source: 'store' },
      NOW,
      FAR,
    );
    expect(expiresAt.getTime() - NOW.getTime()).toBe(ENTITLEMENT_TOKEN_TTL_SEC * 1000);
    expect(ENTITLEMENT_TOKEN_TTL_SEC).toBe(86_400);
    const claims = await verifyEntitlementToken({ ENTITLEMENT_PUBLIC_KEY: k.publicKey }, token, NOW);
    expect(claims).toMatchObject({ sub: 'u1', deviceId: 'd1', premium: true, source: 'store' });
    expect(JSON.parse(Buffer.from(token.split('.')[0] as string, 'base64url').toString())).toEqual({
      alg: 'EdDSA',
      typ: 'fincy-ent+jwt',
    });
  });

  it('never outlives the entitlement it vouches for', async () => {
    const k = await generateTestKeys();
    const end = new Date(NOW.getTime() + 2 * 3600_000);
    const { token, expiresAt } = await signEntitlementToken(
      { ENTITLEMENT_PRIVATE_KEY: k.privateKey },
      { sub: 'u1', deviceId: 'd1', premium: true, source: 'referral' },
      NOW,
      end,
    );
    expect(expiresAt.getTime()).toBe(end.getTime());
    const after = new Date(end.getTime() + 1000);
    await expect(verifyEntitlementToken({ ENTITLEMENT_PUBLIC_KEY: k.publicKey }, token, after)).rejects.toThrow();
  });

  it('is rejected after expiry', async () => {
    const k = await generateTestKeys();
    const { token } = await signEntitlementToken(
      { ENTITLEMENT_PRIVATE_KEY: k.privateKey },
      { sub: 'u1', deviceId: 'd1', premium: true, source: null },
      NOW,
      FAR,
    );
    const later = new Date(NOW.getTime() + (ENTITLEMENT_TOKEN_TTL_SEC + 1) * 1000);
    await expect(verifyEntitlementToken({ ENTITLEMENT_PUBLIC_KEY: k.publicKey }, token, later)).rejects.toThrow();
  });

  it('an access token is not an entitlement token, and another key does not verify', async () => {
    const k = await generateTestKeys();
    const other = await generateTestKeys();
    const access = await signAccessToken({ JWT_PRIVATE_KEY: k.privateKey }, 'u1');
    await expect(verifyEntitlementToken({ ENTITLEMENT_PUBLIC_KEY: k.publicKey }, access)).rejects.toThrow();
    const { token } = await signEntitlementToken(
      { ENTITLEMENT_PRIVATE_KEY: k.privateKey },
      { sub: 'u1', deviceId: 'd1', premium: true, source: 'referral' },
      new Date(),
      FAR,
    );
    await expect(verifyEntitlementToken({ ENTITLEMENT_PUBLIC_KEY: other.publicKey }, token)).rejects.toThrow();
    const key = await importPKCS8(k.privateKey, 'EdDSA');
    const wrongTyp = await new SignJWT({}).setProtectedHeader({ alg: 'EdDSA', typ: 'JWT' }).setSubject('u1').setExpirationTime('1h').sign(key);
    await expect(verifyEntitlementToken({ ENTITLEMENT_PUBLIC_KEY: k.publicKey }, wrongTyp)).rejects.toThrow();
  });

  it('fails without configured keys', async () => {
    await expect(
      signEntitlementToken({ ENTITLEMENT_PRIVATE_KEY: undefined }, { sub: 'u', deviceId: 'd', premium: true, source: null }, NOW, FAR),
    ).rejects.toThrow('not configured');
    await expect(verifyEntitlementToken({ ENTITLEMENT_PUBLIC_KEY: undefined }, 'x')).rejects.toThrow('not configured');
  });
});

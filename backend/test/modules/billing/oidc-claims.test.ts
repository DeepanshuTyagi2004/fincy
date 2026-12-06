import { describe, expect, it } from 'vitest';
import { claimsFromPayload } from '../../../src/modules/billing/oidc-claims.js';

describe('claimsFromPayload', () => {
  it('reads email and verification, and fails closed on anything missing', () => {
    expect(claimsFromPayload({ email: 'a@b.c', email_verified: true })).toEqual({ email: 'a@b.c', emailVerified: true });
    expect(claimsFromPayload({ email: 'a@b.c', email_verified: false })).toEqual({ email: 'a@b.c', emailVerified: false });
    expect(claimsFromPayload({})).toEqual({ email: null, emailVerified: false });
    expect(claimsFromPayload(undefined)).toEqual({ email: null, emailVerified: false });
  });
});

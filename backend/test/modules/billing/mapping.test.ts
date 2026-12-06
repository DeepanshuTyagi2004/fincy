import { afterEach, describe, expect, it, vi } from 'vitest';
import { mapAppleSubscription } from '../../../src/modules/billing/apple-mapping.js';
import { mapGoogleSubscription } from '../../../src/modules/billing/google-mapping.js';
import { isKnownProduct, PRODUCTS } from '../../../src/modules/billing/products.js';
import { grantsAccess, mapAppleStatus, mapGoogleState } from '../../../src/modules/billing/states.js';
import { StoreError } from '../../../src/modules/billing/store.js';
import { appleFixture, googleFixture } from '../../support/billing.js';

const U = '3f2b8c1e-0000-4000-8000-000000000001';

afterEach(() => vi.restoreAllMocks());

describe('products', () => {
  it('prices are integer paise and unknown ids are rejected', () => {
    expect(PRODUCTS.premium_monthly.pricePaise).toBe(9900);
    expect(PRODUCTS.premium_yearly.pricePaise).toBe(79900);
    expect(isKnownProduct('premium_monthly')).toBe(true);
    expect(isKnownProduct('premium_lifetime')).toBe(false);
    expect(isKnownProduct('toString')).toBe(false);
  });
});

describe('state mapping', () => {
  it.each([
    ['SUBSCRIPTION_STATE_ACTIVE', 'active'],
    ['SUBSCRIPTION_STATE_IN_GRACE_PERIOD', 'grace'],
    ['SUBSCRIPTION_STATE_ON_HOLD', 'on_hold'],
    ['SUBSCRIPTION_STATE_PAUSED', 'paused'],
    ['SUBSCRIPTION_STATE_CANCELED', 'canceled'],
    ['SUBSCRIPTION_STATE_EXPIRED', 'expired'],
    ['SUBSCRIPTION_STATE_PENDING', 'pending'],
    ['SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED', 'expired'],
  ])('google %s -> %s', (google, ours) => {
    expect(mapGoogleState(google)).toBe(ours);
  });

  it('unknown google state means no access and an alert', () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    expect(mapGoogleState('SUBSCRIPTION_STATE_NEW_THING')).toBe('expired');
    expect(mapGoogleState(undefined)).toBe('expired');
    expect(mapGoogleState(null)).toBe('expired');
    expect(warn).toHaveBeenCalledWith('unknown_store_state', { platform: 'google' });
  });

  it.each([
    [1, true, 'active'],
    [1, false, 'canceled'],
    [2, true, 'expired'],
    [3, true, 'on_hold'],
    [4, true, 'grace'],
    [5, true, 'revoked'],
  ] as const)('apple status %s autoRenews=%s -> %s', (status, renews, ours) => {
    expect(mapAppleStatus(status, renews)).toBe(ours);
  });

  it('unknown apple status means no access and an alert', () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    expect(mapAppleStatus(99, true)).toBe('expired');
    expect(mapAppleStatus(undefined, true)).toBe('expired');
    expect(warn).toHaveBeenCalledWith('unknown_store_state', { platform: 'apple' });
  });

  it('access only in active, grace, canceled and only before valid_until', () => {
    const now = new Date('2026-12-06T12:00:00Z');
    const future = new Date('2026-12-07T12:00:00Z');
    const past = new Date('2026-12-05T12:00:00Z');
    for (const s of ['active', 'grace', 'canceled'] as const) expect(grantsAccess(s, future, now)).toBe(true);
    for (const s of ['pending', 'on_hold', 'paused', 'expired', 'revoked'] as const) {
      expect(grantsAccess(s, future, now)).toBe(false);
    }
    expect(grantsAccess('active', past, now)).toBe(false);
    expect(grantsAccess('active', now, now)).toBe(false);
    expect(grantsAccess('active', null, now)).toBe(false);
  });
});

describe('google mapping', () => {
  it('maps an active recorded answer', () => {
    const snap = mapGoogleSubscription(googleFixture('active', U));
    expect(snap).toMatchObject({
      productId: 'premium_monthly',
      state: 'active',
      accountLink: U,
      environment: 'production',
      acknowledged: false,
      linkedPurchaseId: null,
    });
    expect(snap.expiresAt?.toISOString()).toBe('2027-01-05T11:00:00.000Z');
  });

  it('maps grace, hold, canceled, expired and pending fixtures', () => {
    expect(mapGoogleSubscription(googleFixture('grace', U)).state).toBe('grace');
    expect(mapGoogleSubscription(googleFixture('on-hold', U)).state).toBe('on_hold');
    expect(mapGoogleSubscription(googleFixture('canceled', U)).state).toBe('canceled');
    expect(mapGoogleSubscription(googleFixture('expired', U)).state).toBe('expired');
    expect(mapGoogleSubscription(googleFixture('pending', U)).state).toBe('pending');
    expect(mapGoogleSubscription(googleFixture('grace', U)).acknowledged).toBe(true);
  });

  it('flags test purchases as sandbox, keeps the link, drops the linked token from the raw copy', () => {
    const raw = { ...googleFixture('active', U), testPurchase: {}, linkedPurchaseToken: 'old-token' };
    const snap = mapGoogleSubscription(raw);
    expect(snap.environment).toBe('sandbox');
    expect(snap.linkedPurchaseId).toBe('old-token');
    expect(JSON.stringify(snap.raw)).not.toContain('old-token');
  });

  it('has no link or expiry when the answer lacks them, and treats a bad date as none', () => {
    const raw = googleFixture('active', U);
    delete raw.externalAccountIdentifiers;
    expect(mapGoogleSubscription(raw).accountLink).toBeNull();
    const item = (raw.lineItems ?? [])[0] ?? {};
    delete item.expiryTime;
    expect(mapGoogleSubscription(raw).expiresAt).toBeNull();
    item.expiryTime = 'not a date';
    expect(mapGoogleSubscription(raw).expiresAt).toBeNull();
  });

  it('rejects an answer without a product', () => {
    expect(() => mapGoogleSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE' })).toThrow(StoreError);
    expect(() => mapGoogleSubscription({ lineItems: [{ productId: null }] })).toThrow(StoreError);
  });
});

describe('apple mapping', () => {
  it('maps active and canceled (auto-renew off) fixtures', () => {
    const f = appleFixture('active', U);
    const snap = mapAppleSubscription(f.transaction, f.renewal, f.status);
    expect(snap).toMatchObject({
      originalTransactionId: '2000000100000001',
      productId: 'premium_yearly',
      state: 'active',
      accountLink: U,
      environment: 'production',
      acknowledged: true,
    });
    expect(snap.expiresAt?.toISOString()).toBe('2027-12-06T11:00:00.000Z');
    const c = appleFixture('canceled', U);
    expect(mapAppleSubscription(c.transaction, c.renewal, c.status).state).toBe('canceled');
  });

  it('maps expired and billing retry', () => {
    const e = appleFixture('expired', U);
    expect(mapAppleSubscription(e.transaction, e.renewal, e.status).state).toBe('expired');
    const r = appleFixture('retry', U);
    expect(mapAppleSubscription(r.transaction, r.renewal, r.status).state).toBe('on_hold');
  });

  it('uses the grace period end while in grace', () => {
    const f = appleFixture('active', U);
    const grace = mapAppleSubscription(f.transaction, { ...f.renewal, gracePeriodExpiresDate: 1796900000000 }, 4);
    expect(grace.state).toBe('grace');
    expect(grace.expiresAt?.getTime()).toBe(1796900000000);
    const noGraceDate = mapAppleSubscription(f.transaction, f.renewal, 4);
    expect(noGraceDate.expiresAt?.getTime()).toBe(f.transaction.expiresDate);
  });

  it('a revocation date means revoked whatever the status says', () => {
    const f = appleFixture('active', U);
    const snap = mapAppleSubscription({ ...f.transaction, revocationDate: 1796600000000 }, f.renewal, 1);
    expect(snap.state).toBe('revoked');
  });

  it('handles missing renewal info, expiry, link and sandbox', () => {
    const f = appleFixture('active', U);
    const { appAccountToken: _a, expiresDate: _e, ...rest } = f.transaction;
    const snap = mapAppleSubscription({ ...rest, environment: 'Sandbox' }, undefined, 1);
    expect(snap).toMatchObject({ accountLink: null, expiresAt: null, environment: 'sandbox', state: 'active' });
  });

  it('lowercases the account token', () => {
    const f = appleFixture('active', 'ABCDEF00-0000-4000-8000-000000000001');
    expect(mapAppleSubscription(f.transaction, f.renewal, 1).accountLink).toBe('abcdef00-0000-4000-8000-000000000001');
  });

  it('rejects a transaction without ids', () => {
    const f = appleFixture('active', U);
    const { originalTransactionId: _o, ...noOriginal } = f.transaction;
    const { productId: _p, ...noProduct } = f.transaction;
    expect(() => mapAppleSubscription(noOriginal, f.renewal, 1)).toThrow(StoreError);
    expect(() => mapAppleSubscription(noProduct, f.renewal, 1)).toThrow(StoreError);
  });
});

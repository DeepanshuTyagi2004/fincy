import { readFileSync } from 'node:fs';
import type { androidpublisher_v3 } from '@googleapis/androidpublisher';
import type { JWSRenewalInfoDecodedPayload, JWSTransactionDecodedPayload } from '@apple/app-store-server-library';
import { createApp } from '../../src/app.js';
import { signAccessToken } from '../../src/http/access-token.js';
import { mapAppleSubscription } from '../../src/modules/billing/apple-mapping.js';
import { mapGoogleSubscription } from '../../src/modules/billing/google-mapping.js';
import {
  StoreError,
  type AppleNotification,
  type AppleVerifier,
  type OidcVerifier,
  type PlayVerifier,
  type StoreSnapshot,
} from '../../src/modules/billing/store.js';
import { testDb, type TestDb } from './db.js';
import { generateTestKeys } from './keys.js';

/** The clock all billing tests share. Fixtures are dated around it. */
export const NOW = new Date('2026-12-06T12:00:00.000Z');
export const PACKAGE = 'app.fincy';
export const RTDN_AUDIENCE = 'https://api.fincy.test/v1/webhooks/google-rtdn';
export const RTDN_EMAIL = 'pubsub@fincy.iam.gserviceaccount.com';

/** Recorded-shape store responses (test/fixtures/billing). `__USER__` is the account link. */
export function googleFixture(name: string, userId: string): androidpublisher_v3.Schema$SubscriptionPurchaseV2 {
  const text = readFileSync(new URL(`../fixtures/billing/google-${name}.json`, import.meta.url), 'utf8');
  return JSON.parse(text.replaceAll('__USER__', userId));
}

export interface AppleFixture {
  transaction: JWSTransactionDecodedPayload;
  renewal: JWSRenewalInfoDecodedPayload;
  status: number;
}

export function appleFixture(name: string, userId: string): AppleFixture {
  const text = readFileSync(new URL(`../fixtures/billing/apple-${name}.json`, import.meta.url), 'utf8');
  return JSON.parse(text.replaceAll('__USER__', userId));
}

/** Google Play at the interface edge: tokens map to recorded `subscriptionsv2.get` answers. */
export class FakePlay implements PlayVerifier {
  subs = new Map<string, androidpublisher_v3.Schema$SubscriptionPurchaseV2>();
  failures = new Map<string, Error>();
  acked: string[] = [];
  ackFails = false;
  cancelled: string[] = [];
  cancelFails = false;
  calls = 0;

  async getSubscription(token: string): Promise<StoreSnapshot> {
    this.calls++;
    const failure = this.failures.get(token);
    if (failure !== undefined) throw failure;
    const raw = this.subs.get(token);
    if (raw === undefined) throw new StoreError('invalid');
    return mapGoogleSubscription(raw);
  }

  async acknowledge(_productId: string, token: string): Promise<void> {
    if (this.ackFails) throw new Error('ack failed');
    this.acked.push(token);
    const raw = this.subs.get(token);
    if (raw !== undefined) raw.acknowledgementState = 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED';
  }

  async cancelSubscription(token: string): Promise<void> {
    if (this.cancelFails) throw new Error('cancel failed');
    this.cancelled.push(token);
  }
}

/** App Store at the interface edge. JWS signatures are not exercised here: `signedTransactionInfo` is a lookup key. */
export class FakeApple implements AppleVerifier {
  txs = new Map<string, AppleFixture>();
  jws = new Map<string, string>();
  notifications = new Map<string, AppleNotification | Error>();
  failures = new Map<string, Error>();
  calls = 0;

  add(jws: string, fixture: AppleFixture): void {
    this.jws.set(jws, fixture.transaction.originalTransactionId as string);
    this.txs.set(fixture.transaction.originalTransactionId as string, fixture);
  }

  private snapshot(id: string) {
    const failure = this.failures.get(id);
    if (failure !== undefined) throw failure;
    const f = this.txs.get(id);
    if (f === undefined) throw new StoreError('invalid');
    return mapAppleSubscription(f.transaction, f.renewal, f.status);
  }

  async verifyTransaction(jws: string) {
    this.calls++;
    const id = this.jws.get(jws);
    if (id === undefined) throw new StoreError('invalid');
    return this.snapshot(id);
  }

  async getSnapshot(id: string): Promise<StoreSnapshot> {
    this.calls++;
    return this.snapshot(id);
  }

  async verifyNotification(signedPayload: string): Promise<AppleNotification> {
    const note = this.notifications.get(signedPayload);
    if (note === undefined) throw new StoreError('invalid');
    if (note instanceof Error) throw note;
    return note;
  }
}

export interface BillingHarness {
  db: TestDb;
  app: ReturnType<typeof createApp>;
  play: FakePlay;
  apple: FakeApple;
  oidc: { claims: { email: string | null; emailVerified: boolean } | Error; calls: { bearer: string; audience: string }[] };
  config: TestDb['config'];
  bearer(userId: string): Promise<string>;
  close(): Promise<void>;
}

/** App with fake store clients over a real, migrated database. */
export async function billingHarness(overrides: Record<string, unknown> = {}): Promise<BillingHarness> {
  const db = await testDb();
  const keys = await generateTestKeys();
  const config = {
    ...db.config,
    GOOGLE_PLAY_PACKAGE_NAME: PACKAGE,
    GOOGLE_RTDN_AUDIENCE: RTDN_AUDIENCE,
    GOOGLE_RTDN_SERVICE_ACCOUNT_EMAIL: RTDN_EMAIL,
    ENTITLEMENT_PRIVATE_KEY: keys.privateKey,
    ENTITLEMENT_PUBLIC_KEY: keys.publicKey,
    STORE_ALLOW_SANDBOX: true,
    ...overrides,
  };
  const play = new FakePlay();
  const apple = new FakeApple();
  const oidc: BillingHarness['oidc'] = { claims: { email: RTDN_EMAIL, emailVerified: true }, calls: [] };
  const verify: OidcVerifier = async (bearer, audience) => {
    oidc.calls.push({ bearer, audience });
    if (oidc.claims instanceof Error) throw oidc.claims;
    return oidc.claims;
  };
  const app = createApp({
    orm: db.orm,
    config,
    deps: { billing: { verifiers: { play, apple, oidc: verify }, now: () => NOW } },
  });
  return {
    db,
    app,
    play,
    apple,
    oidc,
    config,
    bearer: async (userId) => `Bearer ${await signAccessToken(config, userId)}`,
    close: async () => {
      await app.locals.close();
      await db.close();
    },
  };
}

import { APIException, VerificationException, VerificationStatus } from '@apple/app-store-server-library';
import { describe, expect, it, vi } from 'vitest';
import { appleEnvironments, createAppleVerifierFrom, type AppleSide } from '../../../src/modules/billing/apple-flow.js';
import { StoreError } from '../../../src/modules/billing/store.js';
import { appleFixture } from '../../support/billing.js';

const U = '3f2b8c1e-0000-4000-8000-000000000001';
const ID = '2000000100000001';

type Fn = (...args: never[]) => unknown;
interface Script {
  tx?: Fn | Error;
  renewal?: Fn | Error;
  notification?: Fn | Error;
  status?: Fn | Error;
}

/** A fake Apple environment: each SDK call returns a value or throws, as scripted. */
function side(script: Script): AppleSide {
  const run = (v: Fn | Error | undefined, ...args: unknown[]) => {
    if (v instanceof Error) throw v;
    return (v as ((...a: unknown[]) => unknown) | undefined)?.(...args);
  };
  const f = appleFixture('active', U);
  return {
    verifier: {
      verifyAndDecodeTransaction: async (jws: string) => (run(script.tx, jws) ?? f.transaction) as never,
      verifyAndDecodeRenewalInfo: async (jws: string) => (run(script.renewal, jws) ?? f.renewal) as never,
      verifyAndDecodeNotification: async (jws: string) => run(script.notification, jws) as never,
    },
    api: {
      getAllSubscriptionStatuses: async (id: string) =>
        (run(script.status, id) ?? {
          data: [{ lastTransactions: [{ originalTransactionId: ID, status: 1, signedTransactionInfo: 'tx', signedRenewalInfo: 'rn' }] }],
        }) as never,
    },
  };
}
const wrongEnv = () => new VerificationException(VerificationStatus.INVALID_ENVIRONMENT);
const verifier = (...sides: AppleSide[]) => createAppleVerifierFrom(() => sides);

describe('appleEnvironments', () => {
  it('production needs the app id, sandbox needs the flag, production comes first', () => {
    expect(appleEnvironments({ appId: 1, allowSandbox: true, reviewers: [] })).toEqual(['production', 'sandbox']);
    expect(appleEnvironments({ appId: 1, allowSandbox: false, reviewers: [] })).toEqual(['production']);
    expect(appleEnvironments({ appId: undefined, allowSandbox: true, reviewers: [] })).toEqual(['sandbox']);
    expect(appleEnvironments({ appId: undefined, allowSandbox: false, reviewers: [] })).toEqual([]);
  });

  it('store reviewers need sandbox verification too, still after production', () => {
    expect(appleEnvironments({ appId: 1, allowSandbox: false, reviewers: ['id'] })).toEqual(['production', 'sandbox']);
    expect(appleEnvironments({ appId: 1, allowSandbox: false, reviewers: [] })).toEqual(['production']);
  });
});

describe('apple verifier flow', () => {
  it('no environment configured is unavailable', async () => {
    await expect(verifier().getSnapshot(ID)).rejects.toMatchObject({ kind: 'unavailable' });
  });

  it('a sandbox JWS moves on from production to sandbox', async () => {
    const snap = await verifier(side({ tx: wrongEnv() }), side({})).verifyTransaction('jws');
    expect(snap).toMatchObject({ originalTransactionId: ID, productId: 'premium_yearly', state: 'active' });
  });

  it('in production-only mode a sandbox JWS is invalid, never accepted', async () => {
    await expect(verifier(side({ tx: wrongEnv() })).verifyTransaction('jws')).rejects.toMatchObject({ kind: 'invalid' });
  });

  it('an Apple 404 moves on; 404 everywhere is invalid', async () => {
    const snap = await verifier(side({ status: new APIException(404) }), side({})).getSnapshot(ID);
    expect(snap.state).toBe('active');
    await expect(verifier(side({ status: new APIException(404) })).getSnapshot(ID)).rejects.toMatchObject({ kind: 'invalid' });
  });

  it('classifies other failures: bad signature invalid, transient or API trouble unavailable', async () => {
    const kind = async (err: unknown) => {
      const v = verifier(side({ tx: err as Error }));
      return v.verifyTransaction('jws').catch((e: StoreError) => e.kind);
    };
    expect(await kind(new VerificationException(VerificationStatus.VERIFICATION_FAILURE))).toBe('invalid');
    expect(await kind(new VerificationException(VerificationStatus.INVALID_APP_IDENTIFIER))).toBe('invalid');
    expect(await kind(new VerificationException(VerificationStatus.RETRYABLE_VERIFICATION_FAILURE))).toBe('unavailable');
    expect(await kind(new StoreError('invalid'))).toBe('invalid');
    expect(await kind(new APIException(400))).toBe('invalid');
    expect(await kind(new APIException(500))).toBe('unavailable');
    expect(await kind(new Error('network'))).toBe('unavailable');
  });

  it('a transaction without an id is invalid', async () => {
    const v = verifier(side({ tx: () => ({ productId: 'premium_yearly' }) }));
    await expect(v.verifyTransaction('jws')).rejects.toMatchObject({ kind: 'invalid' });
  });

  it('confirms the client JWS with the server API: no matching status is invalid', async () => {
    await expect(verifier(side({ status: () => ({}) })).getSnapshot(ID)).rejects.toMatchObject({ kind: 'invalid' });
    await expect(verifier(side({ status: () => ({ data: [{}] }) })).getSnapshot(ID)).rejects.toMatchObject({ kind: 'invalid' });
    const other = () => ({ data: [{ lastTransactions: [{ originalTransactionId: 'other', signedTransactionInfo: 'x' }] }] });
    await expect(verifier(side({ status: other })).getSnapshot(ID)).rejects.toMatchObject({ kind: 'invalid' });
    const noJws = () => ({ data: [{ lastTransactions: [{ originalTransactionId: ID }] }] });
    await expect(verifier(side({ status: noJws })).getSnapshot(ID)).rejects.toMatchObject({ kind: 'invalid' });
  });

  it('works without renewal info', async () => {
    const noRenewal = () => ({ data: [{ lastTransactions: [{ originalTransactionId: ID, status: 1, signedTransactionInfo: 'tx' }] }] });
    const renewal = vi.fn();
    const s = side({ status: noRenewal, renewal });
    expect((await verifier(s).getSnapshot(ID)).state).toBe('active');
    expect(renewal).not.toHaveBeenCalled();
  });

  it('decodes a notification with its inner transaction and event time', async () => {
    const notification = () => ({
      notificationUUID: 'uuid-1',
      notificationType: 'DID_RENEW',
      signedDate: 1796558400000,
      data: { signedTransactionInfo: 'inner' },
    });
    const note = await verifier(side({ notification })).verifyNotification('jws');
    expect(note).toEqual({ uuid: 'uuid-1', type: 'DID_RENEW', originalTransactionId: ID, eventTime: new Date(1796558400000) });
  });

  it('a notification without data or date still decodes', async () => {
    const notification = () => ({ notificationUUID: 'uuid-2', notificationType: 'TEST' });
    const note = await verifier(side({ notification })).verifyNotification('jws');
    expect(note).toEqual({ uuid: 'uuid-2', type: 'TEST', originalTransactionId: null, eventTime: null });
  });

  it('rejects a notification without a UUID: never deduped under an empty id', async () => {
    for (const notificationUUID of [undefined, '']) {
      const notification = () => ({ notificationUUID, notificationType: 'DID_RENEW' });
      await expect(verifier(side({ notification })).verifyNotification('jws')).rejects.toMatchObject({ kind: 'invalid' });
    }
  });
});

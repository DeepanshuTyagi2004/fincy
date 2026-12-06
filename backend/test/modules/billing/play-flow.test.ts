import { describe, expect, it } from 'vitest';
import { classifyPlayError, createPlayVerifierFrom, type PlayApi } from '../../../src/modules/billing/play-flow.js';
import { StoreError } from '../../../src/modules/billing/store.js';
import { googleFixture } from '../../support/billing.js';

const U = '3f2b8c1e-0000-4000-8000-000000000001';

describe('classifyPlayError', () => {
  it.each([
    [{ status: 400 }, 'invalid'],
    [{ status: 404 }, 'invalid'],
    [{ status: 410 }, 'invalid'],
    [{ code: '404' }, 'invalid'],
    [{ status: 401 }, 'unavailable'],
    [{ status: 403 }, 'unavailable'],
    [{ status: 429 }, 'unavailable'],
    [{ status: 500 }, 'unavailable'],
    [{ code: 'ECONNRESET' }, 'unavailable'],
    [new Error('no status'), 'unavailable'],
  ])('%j -> %s', (err, kind) => {
    expect(classifyPlayError(err)).toMatchObject({ kind });
  });

  it('keeps a StoreError as it is', () => {
    const err = new StoreError('invalid');
    expect(classifyPlayError(err)).toBe(err);
  });
});

describe('play verifier flow', () => {
  const api = (over: Partial<PlayApi> = {}): PlayApi => ({
    get: async () => googleFixture('active', U),
    acknowledge: async () => undefined,
    ...over,
  });

  it('maps a subscription and acknowledges', async () => {
    const acked: string[][] = [];
    const v = createPlayVerifierFrom(() => api({ acknowledge: async (p, t) => void acked.push([p, t]) }));
    expect((await v.getSubscription('t')).state).toBe('active');
    await v.acknowledge('premium_monthly', 't');
    expect(acked).toEqual([['premium_monthly', 't']]);
  });

  it('turns SDK errors into store errors, including a missing configuration', async () => {
    const rejected = createPlayVerifierFrom(() => api({ get: async () => Promise.reject({ status: 404 }) }));
    await expect(rejected.getSubscription('t')).rejects.toMatchObject({ kind: 'invalid' });
    const down = createPlayVerifierFrom(() => api({ acknowledge: async () => Promise.reject({ status: 503 }) }));
    await expect(down.acknowledge('p', 't')).rejects.toMatchObject({ kind: 'unavailable' });
    const unconfigured = createPlayVerifierFrom(() => {
      throw new StoreError('unavailable');
    });
    await expect(unconfigured.getSubscription('t')).rejects.toMatchObject({ kind: 'unavailable' });
  });
});

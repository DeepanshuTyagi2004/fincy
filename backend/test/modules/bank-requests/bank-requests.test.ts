import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { bankKey } from '../../../src/modules/bank-requests/bank-requests.routes.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { testApp, type TestApp } from '../../support/app.js';
import { createUser } from '../../support/users.js';

let t: TestApp;
beforeAll(async () => {
  t = await testApp();
});
afterAll(() => t.close());

async function signedIn() {
  const user = await createUser(t.db.orm.em.fork());
  return { id: user.id, auth: await t.bearer(user.id) };
}
const post = (auth: string, body: unknown) => request(t.app).post('/v1/bank-requests').set('Authorization', auth).send(body as object);
const rows = (userId: string) =>
  t.db.orm.em.fork().getConnection().execute<{ bank_name: string; bank_key: string }[]>(
    'select bank_name, bank_key from bank_requests where user_id = ?',
    [userId],
  );

describe('bankKey', () => {
  it('trims, lower-cases and collapses whitespace', () => expect(bankKey('  Kotak \t Mahindra  Bank ')).toBe('kotak mahindra bank'));
});

describe('POST /v1/bank-requests', () => {
  it('stores a trimmed name and its lower-cased key', async () => {
    const u = await signedIn();
    await post(u.auth, { bankName: '  Kotak   Mahindra Bank ' }).expect(204);
    expect(await rows(u.id)).toEqual([{ bank_name: 'Kotak   Mahindra Bank', bank_key: 'kotak mahindra bank' }]);
  });

  it('rejects empty, 1-char, 81-char and extra fields', async () => {
    const bodies = [{}, { bankName: '' }, { bankName: '   ' }, { bankName: 'A' }, { bankName: 'a'.repeat(81) }, { bankName: 'Fino', extra: 1 }];
    for (const body of bodies) {
      // the limiter counts every attempt, so each invalid body uses its own user
      const res = await post((await signedIn()).auth, body).expect(400);
      expect(res.body.error).toBe('invalid_request');
    }
  });

  it('needs sign-in', async () => {
    await request(t.app).post('/v1/bank-requests').send({ bankName: 'Fino' }).expect(401);
  });

  it('allows 5 a day per user', async () => {
    const u = await signedIn();
    for (let i = 0; i < 5; i += 1) await post(u.auth, { bankName: `Bank ${i}` }).expect(204);
    await post(u.auth, { bankName: 'Bank 6' }).expect(429);
    const other = await signedIn();
    await post(other.auth, { bankName: 'Bank 6' }).expect(204);
  });

  it('account deletion removes the requests', async () => {
    const u = await signedIn();
    const keep = await signedIn();
    await post(u.auth, { bankName: 'Fino Payments' }).expect(204);
    await post(keep.auth, { bankName: 'Fino Payments' }).expect(204);
    await t.db.orm.em.fork().transactional((tx) => cleanupDeletedAccount(tx, u.id));
    expect(await rows(u.id)).toEqual([]);
    expect(await rows(keep.id)).toHaveLength(1);
  });
});

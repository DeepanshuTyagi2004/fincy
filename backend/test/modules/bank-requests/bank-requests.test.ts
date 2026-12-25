import { readFileSync } from 'node:fs';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { bankKey, purgeBankSamples } from '../../../src/modules/bank-requests/bank-requests.routes.js';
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
/** Also read by the engine's mask_sample_test.dart: what the phone sends, the server accepts. */
const shared = JSON.parse(readFileSync(new URL('../../fixtures/bank_samples.json', import.meta.url), 'utf8')) as {
  masked: { text: string; masked: string }[];
  refused: string[];
};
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

  const samples = async (userId: string) =>
    (
      await t.db.orm.em.fork().getConnection().execute<{ sample: string | null }[]>(
        'select sample from bank_requests where user_id = ? order by bank_name',
        [userId],
      )
    ).map((r) => r.sample);
  const SAMPLE = 'Rs.000.00 debited from A/c XX0000 on 00-00-00. Avl. Bal Rs.0,000. Info. UPI Ref. No 000000 Xxxx';

  it('stores a masked sample, and null without one', async () => {
    const u = await signedIn();
    await post(u.auth, { bankName: 'A bank', sample: ` ${SAMPLE}\nXxxx <link> ` }).expect(204);
    await post(u.auth, { bankName: 'B bank' }).expect(204);
    expect(await samples(u.id)).toEqual([`${SAMPLE}\nXxxx <link>`, null]);
  });

  it('takes 500 characters and refuses one more', async () => {
    const u = await signedIn();
    await post(u.auth, { bankName: 'Fino', sample: 'x'.repeat(500) }).expect(204);
    await post(u.auth, { bankName: 'Fino', sample: 'x'.repeat(501) }).expect(400);
  });

  it('takes no sender', async () => {
    const u = await signedIn();
    await post(u.auth, { bankName: 'Fino', sender: 'XXXXBK' }).expect(400);
  });

  it('accepts what the phone sends', async () => {
    for (const { masked } of shared.masked) {
      const u = await signedIn();
      await post(u.auth, { bankName: 'Fino', sample: masked }).expect(204);
      expect(await samples(u.id)).toEqual([masked]);
    }
  });

  it('refuses a sample that is not masked, and stores nothing', async () => {
    const bad = [
      'Rs.100 debited',
      'balance ५००',
      'a/c ⑤',
      'pay someone@okbank',
      'pay someone＠okbank',
      'see http://x',
      'see HTTPS',
      'visit WWW.xxxx',
      'click bit.ly now',
      'visit xxxx.co.in',
      'visit xxxx.com.',
      'visit xxxx.zz/pay',
      'visit xxxx.co\u200bm',
      'xxxx\u0000xxxx',
      '',
      ...shared.refused,
    ];
    for (const value of bad) {
      const u = await signedIn();
      const res = await post(u.auth, { bankName: 'Fino', sample: value });
      expect([value, res.status, res.body.error]).toEqual([value, 400, 'invalid_request']);
      expect(await samples(u.id)).toEqual([]);
    }
  });

  it('removes samples after 180 days and keeps the request', async () => {
    const u = await signedIn();
    await post(u.auth, { bankName: 'A bank', sample: SAMPLE }).expect(204);
    await post(u.auth, { bankName: 'B bank' }).expect(204);
    const em = () => t.db.orm.em.fork();
    const day = 24 * 60 * 60 * 1000;
    await purgeBankSamples(em(), new Date(Date.now() + 179 * day));
    expect(await samples(u.id)).toEqual([SAMPLE, null]);
    expect(await purgeBankSamples(em(), new Date(Date.now() + 181 * day))).toBeGreaterThanOrEqual(1);
    expect(await samples(u.id)).toEqual([null, null]);
    expect(await rows(u.id)).toHaveLength(2);
    expect(await purgeBankSamples(em(), new Date(Date.now() + 181 * day))).toBe(0);
  });

  it('a token that outlived its account stores nothing', async () => {
    const u = await signedIn();
    await t.db.orm.em.fork().getConnection().execute('update users set deleted_at = now() where id = ?', [u.id]);
    const res = await post(u.auth, { bankName: 'Fino Payments' }).expect(401);
    expect(res.body.error).toBe('unauthorized');
    expect(await rows(u.id)).toEqual([]);
  });

  it('account deletion removes the requests', async () => {
    const u = await signedIn();
    const keep = await signedIn();
    await post(u.auth, { bankName: 'Fino Payments', sample: SAMPLE }).expect(204);
    await post(keep.auth, { bankName: 'Fino Payments' }).expect(204);
    await t.db.orm.em.fork().transactional((tx) => cleanupDeletedAccount(tx, u.id));
    expect(await rows(u.id)).toEqual([]);
    expect(await rows(keep.id)).toHaveLength(1);
  });
});

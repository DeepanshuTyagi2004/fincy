import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { REGISTRY_CATEGORIES, RegistryVoteSchema } from '../../../src/modules/registry/registry.entity.js';
import { summarise } from '../../../src/modules/registry/registry.routes.js';
import { hashUpiId, normaliseUpiId, storageKey } from '../../../src/modules/registry/upi-hash.js';
import { UserSchema } from '../../../src/modules/users/user.entity.js';
import { testApp, type TestApp } from '../../support/app.js';
import { createUser } from '../../support/users.js';

let t: TestApp;
beforeAll(async () => {
  t = await testApp();
});
afterAll(() => t.close());

const VECTOR = '11e9132f813610b7d6694eeaab04e88b87fdafbc83843f2963ed386737850f98';
const HASH = 'a'.repeat(64);

async function voter(optIn = true) {
  const em = t.db.orm.em.fork();
  const user = await createUser(em, { registryOptIn: optIn });
  return { id: user.id, auth: await t.bearer(user.id) };
}
function vote(auth: string, upiHash: string, category: string) {
  return request(t.app).post('/v1/registry/votes').set('Authorization', auth).send({ upiHash, category });
}

describe('upi hash', () => {
  it('normalises', () => expect(normaliseUpiId('  Shop@OKBank ')).toBe('shop@okbank'));
  it('test vectors', () => {
    expect(hashUpiId('salt', 'a@b')).toBe(VECTOR);
    expect(hashUpiId('salt', '  A@B ')).toBe(VECTOR);
    expect(hashUpiId('fincy-salt-1', ' Shop@OKBank')).toBe('ccb8db1384ac6ef0061f05e123f2f12e57ef961aa90b933b0e3cc6ccd9125371');
    expect(hashUpiId('', 'x@y')).toBe('da8ab15ab20a97cf2be6c7a03fed5c3ab545e5d6ea72ed8ab867732c66d024ab');
  });
});

describe('storageKey', () => {
  it('is a keyed, consistent HMAC', () => {
    const a = storageKey('p'.repeat(32), HASH);
    expect(a).toMatch(/^[0-9a-f]{64}$/);
    expect(a).not.toBe(HASH);
    expect(storageKey('p'.repeat(32), HASH)).toBe(a);
    expect(storageKey('q'.repeat(32), HASH)).not.toBe(a);
  });
});

describe('summarise', () => {
  it('hides everything below 5 voters', () => {
    expect(summarise([{ category: 'food', count: 4 }])).toEqual({ total: 0 });
  });
  it('top 5 with integer shares, ties by name', () => {
    const counts = ['food', 'rent', 'fuel', 'travel', 'other', 'shopping'].map((category) => ({ category, count: 1 }));
    counts[0]!.count = 5;
    expect(summarise(counts)).toEqual({
      total: 10,
      top: [
        { category: 'food', share: 50 },
        { category: 'fuel', share: 10 },
        { category: 'other', share: 10 },
        { category: 'rent', share: 10 },
        { category: 'shopping', share: 10 },
      ],
    });
  });
});

describe('summarise rounding', () => {
  it('rounds each share independently (3/3/1 of 7)', () => {
    const r = summarise([
      { category: 'food', count: 3 },
      { category: 'rent', count: 3 },
      { category: 'fuel', count: 1 },
    ]);
    expect(r.top!.map((x) => x.share)).toEqual([43, 43, 14]);
  });
});

describe('POST /v1/registry/votes', () => {
  it('refuses a health vote: medical categories are never shared (#20)', async () => {
    const u = await voter();
    await vote(u.auth, HASH, 'health').expect(400);
    await vote(u.auth, HASH, 'investments').expect(204);
  });

  it('401 without token', async () => {
    await request(t.app).post('/v1/registry/votes').send({}).expect(401);
  });
  it('403 when not opted in', async () => {
    const u = await voter(false);
    const res = await vote(u.auth, HASH, 'food').expect(403);
    expect(res.body.error).toBe('registry_opt_in_required');
    expect(await t.db.orm.em.fork().count(RegistryVoteSchema, { user: u.id })).toBe(0);
  });
  it('401 for a deleted user', async () => {
    const u = await voter();
    const em = t.db.orm.em.fork();
    (await em.findOneOrFail(UserSchema, u.id)).deletedAt = new Date();
    await em.flush();
    await vote(u.auth, HASH, 'food').expect(401);
  });
  it.each([
    ['loan'],
    ['medical'],
    [''],
  ])('400 for category %j', async (category) => {
    const u = await voter();
    await vote(u.auth, HASH, category).expect(400);
  });
  it.each([['A'.repeat(64)], ['a'.repeat(63)], ['g'.repeat(64)], ['shop@okbank']])('400 for hash %s', async (h) => {
    const u = await voter();
    await vote(u.auth, h, 'food').expect(400);
  });
  it('400 for extra keys', async () => {
    const u = await voter();
    await request(t.app)
      .post('/v1/registry/votes')
      .set('Authorization', u.auth)
      .send({ upiHash: HASH, category: 'food', upiId: 'x@y' })
      .expect(400);
  });
  it('accepts every general category; re-vote updates, one row per user+hash', async () => {
    const u = await voter();
    const h = 'b'.repeat(64);
    for (const c of REGISTRY_CATEGORIES) await vote(u.auth, h, c).expect(204);
    await vote(u.auth, h, 'rent').expect(204);
    const rows = await t.db.orm.em.fork().find(RegistryVoteSchema, { user: u.id });
    expect(rows).toHaveLength(1);
    expect(rows[0]!.upiHash).toBe(storageKey(t.db.config.REGISTRY_PEPPER, h));
    expect(rows[0]!.upiHash).not.toBe(h);
    expect(rows[0]!.category).toBe('rent');
  });
  it('rate limits per user (30/min)', async () => {
    const u = await voter();
    const other = await voter();
    for (let i = 0; i < 30; i++) await vote(u.auth, HASH, 'food').expect(204);
    await vote(u.auth, HASH, 'food').expect(429);
    await vote(other.auth, HASH, 'food').expect(204);
  });
});

describe('GET /v1/registry/:upiHash', () => {
  const get = (auth: string, h: string) => request(t.app).get(`/v1/registry/${h}`).set('Authorization', auth);

  it('401 without token, 400 for a bad hash', async () => {
    await request(t.app).get(`/v1/registry/${HASH}`).expect(401);
    const u = await voter();
    await get(u.auth, 'nothex').expect(400);
  });
  it('403 when the reader is not opted in; 401 when deleted', async () => {
    const u = await voter(false);
    expect((await get(u.auth, HASH).expect(403)).body.error).toBe('registry_opt_in_required');
    const d = await voter();
    const em = t.db.orm.em.fork();
    (await em.findOneOrFail(UserSchema, d.id)).deletedAt = new Date();
    await em.flush();
    await get(d.auth, HASH).expect(401);
  });
  it('opted-out voters stop counting toward k', async () => {
    const h = 'f'.repeat(64);
    const reader = await voter();
    const voters = [];
    for (let i = 0; i < 5; i++) {
      const v = await voter();
      await vote(v.auth, h, 'food').expect(204);
      voters.push(v);
    }
    expect((await get(reader.auth, h).expect(200)).body.total).toBe(5);
    const em = t.db.orm.em.fork();
    (await em.findOneOrFail(UserSchema, voters[0]!.id)).registryOptIn = false;
    await em.flush();
    expect((await get(reader.auth, h).expect(200)).body).toEqual({ total: 0 });
  });
  it('reveals nothing below 5 distinct users', async () => {
    const h = 'c'.repeat(64);
    const reader = await voter();
    for (let i = 0; i < 4; i++) await vote((await voter()).auth, h, 'food').expect(204);
    const res = await get(reader.auth, h).expect(200);
    expect(res.body).toEqual({ total: 0 });
    expect((await get(reader.auth, 'd'.repeat(64)).expect(200)).body).toEqual({ total: 0 });
  });
  it('returns top shares at 5 distinct users; revotes do not add voters', async () => {
    const h = 'e'.repeat(64);
    const first = await voter();
    for (let i = 0; i < 3; i++) await vote(first.auth, h, 'food').expect(204);
    const cats = ['food', 'food', 'groceries', 'other'];
    for (const c of cats) await vote((await voter()).auth, h, c).expect(204);
    const res = await get(first.auth, h).expect(200);
    expect(res.body).toEqual({
      total: 5,
      top: [
        { category: 'food', share: 60 },
        { category: 'groceries', share: 20 },
        { category: 'other', share: 20 },
      ],
    });
  });
});

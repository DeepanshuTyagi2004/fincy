import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { HttpError } from '../../../src/http/errors.js';
import { lookupPerson, normalizePhone } from '../../../src/modules/splits/people.service.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({ orm: db.orm, config: db.config });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

const auth = async (id: string) => `Bearer ${await signAccessToken(db.config, id)}`;
const lookup = async (id: string, phone: unknown) =>
  request(app).post('/v1/people/lookup').set('Authorization', await auth(id)).send({ phone } as object);
let digits = 6_000_000_000 + Math.floor(Math.random() * 900_000_000);
/** A fresh valid Indian number (10 digits starting 6) with its `+91` form. */
const nextPhone = () => String(digits++);

describe('normalizePhone', () => {
  it('accepts the Indian forms and other international numbers', () => {
    for (const raw of ['+91 98765 43210', '09876543210', '9876543210', '919876543210', '(+91) 98765-43210']) {
      expect(normalizePhone(raw)).toBe('+919876543210');
    }
    expect(normalizePhone('+1 (415) 555-0100')).toBe('+14155550100');
  });

  it('rejects anything else with 400', () => {
    for (const raw of ['', 'abc', '12345', '+1234567', '+1234567890123456', '5876543210', '98765432101']) {
      expect(() => normalizePhone(raw)).toThrow(HttpError);
    }
  });
});

describe('lookup', () => {
  it('normalises formats to the same user', async () => {
    const me = await createUser(db.orm.em.fork());
    const bare = nextPhone();
    const friend = await createUser(db.orm.em.fork(), { phoneE164: `+91${bare}`, name: 'Friend', orbHue: 'rose' });
    for (const raw of [`+91 ${bare.slice(0, 5)} ${bare.slice(5)}`, `0${bare}`, bare, `91${bare}`]) {
      const res = await lookup(me.id, raw);
      expect(res.status).toBe(200);
      expect(res.body).toEqual({ onFincy: true, userId: friend.id, name: 'Friend', orbHue: 'rose' });
    }
  });

  it('an unknown number and a deleted user read as not on Fincy', async () => {
    const me = await createUser(db.orm.em.fork());
    const gonePhone = nextPhone();
    await createUser(db.orm.em.fork(), { phoneE164: `+91${gonePhone}`, deletedAt: new Date() });
    expect((await lookup(me.id, nextPhone())).body).toEqual({ onFincy: false });
    expect((await lookup(me.id, gonePhone)).body).toEqual({ onFincy: false });
    expect(await lookupPerson(db.orm.em.fork(), me.id, gonePhone)).toEqual({ onFincy: false });
  });

  it('the caller own number says self, in any format', async () => {
    const me = await createUser(db.orm.em.fork());
    expect((await lookup(me.id, me.phoneE164)).body).toEqual({ onFincy: false, self: true });
    expect(await lookupPerson(db.orm.em.fork(), me.id, me.phoneE164!)).toEqual({ onFincy: false, self: true });
  });

  it('a bad number or body is 400; no token is 401', async () => {
    const me = await createUser(db.orm.em.fork());
    expect((await lookup(me.id, 'not a number')).status).toBe(400);
    expect((await lookup(me.id, 123)).status).toBe(400);
    expect((await request(app).post('/v1/people/lookup').send({ phone: '9876543210' })).status).toBe(401);
  });

  it('the 21st call in a minute is 429', async () => {
    const me = await createUser(db.orm.em.fork());
    for (let i = 0; i < 20; i++) expect((await lookup(me.id, nextPhone())).status).toBe(200);
    const limited = await lookup(me.id, nextPhone());
    expect(limited.status).toBe(429);
    expect(limited.headers['retry-after']).toBeDefined();
  });

  it('the body is never logged, on success, bad input or a malformed body', async () => {
    const me = await createUser(db.orm.em.fork());
    const secret = '9123456780';
    const spies = (['log', 'info', 'warn', 'error', 'debug'] as const).map((m) => vi.spyOn(console, m).mockImplementation(() => undefined));
    try {
      await lookup(me.id, `+91 ${secret}`);
      await lookup(me.id, `${secret}x`);
      await request(app)
        .post('/v1/people/lookup')
        .set('Authorization', await auth(me.id))
        .set('Content-Type', 'application/json')
        .send(`{"phone": "${secret}`);
      const logged = spies.flatMap((s) => s.mock.calls).map((c) => JSON.stringify(c)).join('\n');
      expect(logged).not.toContain(secret);
      expect(logged).not.toContain('9123');
    } finally {
      spies.forEach((s) => s.mockRestore());
    }
  });
});

import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { ConnectionSchema, GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
const entitlements: EntitlementPort = { ...noPremium, isPremium: async () => true };
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({ orm: db.orm, config: db.config, deps: { splits: { entitlements, now: () => new Date('2026-12-12T06:00:00Z') } } });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

const user = (overrides: Record<string, unknown> = {}) => createUser(db.orm.em.fork(), overrides);
const send = async (method: 'get' | 'post', path: string, id: string, body?: unknown) => {
  const r = request(app)[method](path).set('Authorization', `Bearer ${await signAccessToken(db.config, id)}`);
  return body === undefined ? r : r.send(body as object);
};
async function group(name: string, ...users: { id: string }[]) {
  const em = db.orm.em.fork();
  const g = em.create(GroupSchema, { name, createdBy: users[0]!.id } as never);
  for (const u of users) em.create(GroupMemberSchema, { group: g.id, user: u.id } as never);
  await em.flush();
  return g.id;
}
const connect = async (x: { id: string }, y: { id: string }) => {
  const [a, b] = [x.id, y.id].sort() as [string, string];
  const em = db.orm.em.fork();
  em.create(ConnectionSchema, { userA: a, userB: b } as never);
  await em.flush();
};
const sql = async (q: string, params: unknown[] = []) => db.orm.em.fork().execute(q, params as never[]);
/** `payer` paid `paise`; `other` owes `owe` of it. */
const split = async (payer: string, other: string, paise: number, owe: number, extra: Record<string, unknown> = {}) => {
  const res = await send('post', '/v1/splits', payer, {
    paise,
    payerUserId: payer,
    shares: [
      { userId: payer, paise: paise - owe },
      { userId: other, paise: owe },
    ],
    ...extra,
  });
  expect(res.status).toBe(201);
  return res.body.id as string;
};

describe('GET /v1/balances/breakdown', () => {
  it('splits each person into group and one-to-one parts with the right sign, sorted by |net|', async () => {
    const me = await user();
    const y = await user({ name: 'Yash' });
    const z = await user({ name: 'Zed' });
    await connect(me, y);
    const flat = await group('Flat 302', me, y, z);
    await split(me.id, y.id, 10000, 5000, { groupId: flat }); // y owes me 5000 in the group
    await split(y.id, me.id, 2400, 1200); // I owe y 1200 one-to-one
    await split(z.id, me.id, 20000, 10000, { groupId: flat }); // I owe z 10000
    const res = await send('get', '/v1/balances/breakdown', me.id);
    expect(res.status).toBe(200);
    expect(res.body).toEqual([
      {
        userId: z.id,
        name: 'Zed',
        orbHue: expect.any(String),
        netPaise: -10000,
        parts: [{ groupId: flat, groupName: 'Flat 302', netPaise: -10000 }],
      },
      {
        userId: y.id,
        name: 'Yash',
        orbHue: expect.any(String),
        netPaise: 3800,
        parts: [
          { groupId: flat, groupName: 'Flat 302', netPaise: 5000 },
          { groupId: null, groupName: null, netPaise: -1200 },
        ],
      },
    ]);
    // The other side sees the opposite sign.
    const theirs = await send('get', '/v1/balances/breakdown', y.id);
    expect(theirs.body[0]).toMatchObject({ userId: me.id, netPaise: -3800 });
  });

  it('drops zero parts and zero nets, keeps settlements in their part', async () => {
    const me = await user();
    const w = await user({ name: 'Wren' });
    const x = await user({ name: 'Xan' });
    await connect(me, w);
    await connect(me, x);
    const g = await group('Trip', me, w);
    await split(me.id, w.id, 10000, 5000, { groupId: g });
    await split(me.id, w.id, 4000, 2000); // one-to-one stays
    // Settle the group part fully: w pays me 5000 in the group.
    expect((await send('post', '/v1/settlements', w.id, { withUserId: me.id, groupId: g, paise: 5000, direction: 'paid' })).status).toBe(201);
    // x: two one-to-one splits that cancel out.
    await split(me.id, x.id, 2000, 1000);
    await split(x.id, me.id, 2000, 1000);
    const res = await send('get', '/v1/balances/breakdown', me.id);
    expect(res.body).toEqual([
      { userId: w.id, name: 'Wren', orbHue: expect.any(String), netPaise: 2000, parts: [{ groupId: null, groupName: null, netPaise: 2000 }] },
    ]);
  });

  it('keeps a person whose parts cancel to zero (they can be settled); a deleted user keeps the debt, as in /balances', async () => {
    const me = await user();
    const p = await user({ name: 'Pia' });
    const gone = await user({ name: 'Gone' });
    await connect(me, p);
    await connect(me, gone);
    const g = await group('G', me, p);
    await split(me.id, p.id, 10000, 5000, { groupId: g }); // +5000
    await split(p.id, me.id, 10000, 5000); // -5000
    await split(me.id, gone.id, 2000, 1000);
    expect((await send('get', '/v1/balances/breakdown', me.id)).body).toMatchObject([
      { userId: gone.id, netPaise: 1000 },
      { userId: p.id, netPaise: 0, parts: [{ netPaise: 5000 }, { netPaise: -5000 }] },
    ]);
    await sql('update users set deleted_at = now() where id = ?', [gone.id]);
    const after = (await send('get', '/v1/balances/breakdown', me.id)).body as { userId: string }[];
    expect(after.map((r) => r.userId)).toEqual([gone.id, p.id]);
  });

  it('excludes deleted splits; a deleted group keeps its part with its last name', async () => {
    const me = await user();
    const q = await user({ name: 'Quin' });
    await connect(me, q);
    const g = await group('Old name', me, q);
    const dead = await split(me.id, q.id, 6000, 3000, { groupId: g });
    await split(me.id, q.id, 10000, 5000, { groupId: g });
    await sql('update splits set deleted_at = now(), deleted_by_id = ? where id = ?', [me.id, dead]);
    await sql('update groups set deleted_at = now() where id = ?', [g]);
    const res = await send('get', '/v1/balances/breakdown', me.id);
    expect(res.body).toEqual([
      { userId: q.id, name: 'Quin', orbHue: expect.any(String), netPaise: 5000, parts: [{ groupId: g, groupName: 'Old name', netPaise: 5000 }] },
    ]);
  });

  it('is empty with no balances and needs auth', async () => {
    const me = await user();
    expect((await send('get', '/v1/balances/breakdown', me.id)).body).toEqual([]);
    expect((await request(app).get('/v1/balances/breakdown')).status).toBe(401);
  });
});

import pg from 'pg';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { createSplitEvents, type PushJob } from '../../../src/modules/push/push.service.js';
import { ConnectionSchema, GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
const entitlements: EntitlementPort = { ...noPremium, isPremium: async () => true };
const jobs: PushJob[] = [];
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({
    orm: db.orm,
    config: db.config,
    deps: {
      splits: {
        entitlements,
        now: () => new Date('2026-12-12T06:00:00Z'),
        splitEvents: createSplitEvents(async (job) => void jobs.push(job)),
      },
    },
  });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

type User = { id: string };
const sql = async (q: string, params: unknown[] = []) => (await db.orm.em.fork().execute(q, params as never[])) as unknown as Record<string, unknown>[];
const send = async (method: 'get' | 'post' | 'delete', path: string, user: User, body?: object) => {
  const r = request(app)[method](path).set('Authorization', `Bearer ${await signAccessToken(db.config, user.id)}`);
  return body === undefined ? r : r.send(body);
};
const pair = async () => {
  const em = db.orm.em.fork();
  const a = await createUser(em, { name: 'Asha' });
  const b = await createUser(em, { name: 'Ben' });
  const [x, y] = [a.id, b.id].sort() as [string, string];
  em.create(ConnectionSchema, { userA: x, userB: y } as never);
  await em.flush();
  return [a, b] as const;
};
/** Groups are paid down oldest first, so each one is made a day after the last. */
let day = 0;
const group = async (name: string, ...users: User[]) => {
  const em = db.orm.em.fork();
  const g = em.create(GroupSchema, { name, createdBy: users[0]!.id, createdAt: new Date(Date.UTC(2026, 0, ++day)) } as never);
  for (const u of users) em.create(GroupMemberSchema, { group: g.id, user: u.id } as never);
  await em.flush();
  return g.id;
};
/** `other` owes `payer` `owe` paise, in `groupId` or outside any group. */
const owes = async (other: User, payer: User, owe: number, groupId?: string) => {
  const res = await send('post', '/v1/splits', payer, {
    paise: owe,
    payerUserId: payer.id,
    shares: [{ userId: other.id, paise: owe }],
    ...(groupId === undefined ? {} : { groupId }),
  });
  expect(res.status).toBe(201);
};
const settle = (from: User, to: User, paise: number, direction: 'paid' | 'received', extra: object = {}) =>
  send('post', '/v1/settlements', from, { withUserId: to.id, paise, direction, ...extra });
/** `[group, net]` of every open part `me` has with `other`; `null` is outside groups. */
const parts = async (me: User, other: User) => {
  const people = (await send('get', '/v1/balances/breakdown', me)).body as {
    userId: string;
    parts: { groupId: string | null; netPaise: number }[];
  }[];
  return (people.find((p) => p.userId === other.id)?.parts ?? []).map((p) => [p.groupId, p.netPaise]);
};
const history = async (me: User, query: string) =>
  (await send('get', `/v1/settlements?${query}`, me)).body.items as Record<string, unknown>[];
const stored = async (a: User) => (await sql('select count(*)::int as n from settlements where user_id = ? and deleted_at is null', [a.id]))[0]!.n;

/** Ben owes Asha 500 in one group; Asha owes Ben 200 in another; 100 to Asha outside groups. Total 400. */
async function mixed() {
  const [a, b] = await pair();
  const flat = await group('Flat', a, b);
  const trip = await group('Trip', a, b);
  await owes(b, a, 50000, flat);
  await owes(a, b, 20000, trip);
  await owes(b, a, 10000);
  return { a, b, flat, trip };
}

describe('a settle-up from Overview (no group)', () => {
  it('closes a part that is in one group, so the group shows no debt and can be left', async () => {
    const [a, b] = await pair();
    const g = await group('Flat', a, b);
    await owes(b, a, 50000, g);
    const res = await settle(a, b, 50000, 'received');
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ groupId: g, paise: 50000, direction: 'received', settleUpId: null });
    expect(await parts(a, b)).toEqual([]);
    expect((await send('get', `/v1/groups/${g}`, a)).body.balances).toEqual([]);
    expect((await send('delete', `/v1/groups/${g}/members/${b.id}`, a)).status).toBe(204);
  });

  it('closes every part of the full total, mixed directions too, as one settle-up and one push', async () => {
    const { a, b, flat, trip } = await mixed();
    jobs.length = 0;
    const res = await settle(a, b, 40000, 'received', { note: 'cash' });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ groupId: null, paise: 40000, direction: 'received', note: 'cash', withUserId: b.id });
    expect(res.body.settleUpId).toBe(res.body.id);
    expect(await parts(a, b)).toEqual([]);
    expect(await parts(b, a)).toEqual([]);
    expect((await send('get', '/v1/balances', a)).body).toEqual([]);
    for (const g of [flat, trip]) expect((await send('get', `/v1/groups/${g}`, a)).body.balances).toEqual([]);
    expect(jobs).toHaveLength(1);
    expect(jobs[0]!.msg.body).toContain('₹400');

    // The pair's history holds the one settle-up; each group holds its own part of it.
    const mine = await history(a, `withUserId=${b.id}`);
    expect(mine).toEqual([res.body]);
    expect(await history(b, `withUserId=${a.id}`)).toMatchObject([{ id: res.body.id, paise: 40000, direction: 'paid' }]);
    expect(await history(a, `groupId=${flat}`)).toMatchObject([{ paise: 50000, direction: 'received', settleUpId: res.body.id }]);
    expect(await history(a, `groupId=${trip}`)).toMatchObject([{ paise: 20000, direction: 'paid', settleUpId: res.body.id }]);
    expect((await history(a, `withUserId=${b.id}&groupId=${trip}`))[0]!.paise).toBe(20000);
    expect((await send('get', `/v1/settlements/${res.body.id}`, a)).body).toEqual(res.body);
  });

  it('pays a smaller amount down oldest group first, outside groups last, leaving opposite parts alone', async () => {
    const [a, b] = await pair();
    const first = await group('First', a, b);
    const second = await group('Second', a, b);
    const other = await group('Other way', a, b);
    await owes(b, a, 10000);
    await owes(b, a, 30000, second);
    await owes(b, a, 50000, first);
    await owes(a, b, 5000, other);
    expect((await settle(a, b, 60000, 'received')).body).toMatchObject({ paise: 60000, groupId: null });
    expect(await parts(a, b)).toEqual([
      [second, 20000],
      [other, -5000],
      [null, 10000],
    ]);
  });

  it('records what is paid beyond the total outside groups', async () => {
    const { a, b } = await mixed();
    expect((await settle(a, b, 45000, 'received')).body.paise).toBe(45000);
    expect(await parts(a, b)).toEqual([[null, -5000]]);
  });

  it('keeps a person with a zero total but open parts visible, and settles them with no money', async () => {
    const [a, b] = await pair();
    const flat = await group('Flat', a, b);
    const trip = await group('Trip', a, b);
    await owes(b, a, 30000, flat);
    await owes(a, b, 30000, trip);
    const people = (await send('get', '/v1/balances/breakdown', a)).body as Record<string, unknown>[];
    expect(people).toMatchObject([{ userId: b.id, netPaise: 0 }]);
    jobs.length = 0;
    const res = await settle(a, b, 0, 'received');
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ paise: 0, groupId: null });
    expect((await send('get', '/v1/balances/breakdown', a)).body).toEqual([]);
    expect(jobs.map((j) => j.msg.body)).toEqual(['Asha settled up your balances with you']);
  });

  it('takes zero only to cancel open parts that add up to nothing', async () => {
    const { a, b, flat } = await mixed();
    expect((await settle(a, b, 0, 'received')).status).toBe(400);
    expect((await settle(a, b, 0, 'received', { groupId: flat })).status).toBe(400);
    const [c, d] = await pair();
    expect((await settle(c, d, 0, 'paid')).status).toBe(400);
    expect(await stored(a)).toBe(0);
  });

  it('closes a part in a group the other person left, needing no connection', async () => {
    const [a, b] = await pair();
    const g = await group('Old flat', a, b);
    await owes(b, a, 7000, g);
    await sql('update group_members set left_at = now() where group_id = ? and user_id = ?', [g, b.id]);
    await sql('delete from connections where user_a_id in (?, ?)', [a.id, b.id]);
    // More than is open would write outside groups, to someone no longer connected.
    expect((await settle(a, b, 7001, 'received')).body.error).toBe('not_connected');
    expect((await settle(a, b, 7000, 'paid')).body.error).toBe('not_connected');
    expect((await settle(a, b, 7000, 'received')).status).toBe(201);
    expect(await parts(a, b)).toEqual([]);
  });

  it('closes every part with a deleted account, telling nobody', async () => {
    const { a, b } = await mixed();
    await sql('update users set deleted_at = now() where id = ?', [b.id]);
    jobs.length = 0;
    expect((await settle(a, b, 40001, 'received')).status).toBe(400);
    expect((await settle(a, b, 40000, 'received')).status).toBe(201);
    expect(await parts(a, b)).toEqual([]);
    expect(jobs).toEqual([]);
  });

  it('answers a retry with the same settle-up and saves nothing again', async () => {
    const { a, b } = await mixed();
    const extra = { clientId: crypto.randomUUID() };
    jobs.length = 0;
    const first = await settle(a, b, 40000, 'received', extra);
    const again = await settle(a, b, 40000, 'received', extra);
    expect([again.status, again.body]).toEqual([201, first.body]);
    expect(await stored(a)).toBe(3);
    expect(jobs).toHaveLength(1);
    expect((await settle(a, b, 100, 'received', extra)).body.error).toBe('client_id_reused');
  });

  it.each([
    { name: 'sent twice', ids: () => Array<string>(2).fill(crypto.randomUUID()), rows: 3 },
    // Two real settle-ups: the second finds nothing left and is kept whole outside groups.
    { name: 'recorded twice', ids: () => [crypto.randomUUID(), crypto.randomUUID()], rows: 4 },
  ])('closes each part once when $name at the same time', async ({ ids, rows }) => {
    const { a, b, flat, trip } = await mixed();
    const holder = new pg.Client({ connectionString: db.url });
    await holder.connect();
    await holder.query('begin');
    await holder.query('lock table settlements in exclusive mode');
    const both = Promise.all(ids().map((clientId) => settle(a, b, 40000, 'received', { clientId })));
    for (let waiting = 0; waiting < 2; ) {
      await new Promise((r) => setTimeout(r, 20));
      const [row] = await sql(`select count(*)::int as n from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'`);
      waiting = row!.n as number;
    }
    await holder.query('commit');
    await holder.end();
    expect((await both).map((r) => r.status)).toEqual([201, 201]);
    expect(await stored(a)).toBe(rows);
    expect((await parts(a, b)).filter(([g]) => g === flat || g === trip)).toEqual([]);
  });

  it.each([
    { name: 'from Overview', inGroup: [false, false] },
    { name: 'in the group', inGroup: [true, true] },
    { name: 'from both', inGroup: [false, true] },
  ])('a deleted account is never overpaid by two settle-ups $name at the same time', async ({ inGroup }) => {
    const [a, b] = await pair();
    const flat = await group('Flat', a, b);
    await owes(b, a, 40000, flat);
    await sql('update users set deleted_at = now() where id = ?', [b.id]);
    const holder = new pg.Client({ connectionString: db.url });
    await holder.connect();
    await holder.query('begin');
    await holder.query('lock table settlements in exclusive mode');
    const both = Promise.all(
      inGroup.map((grouped) =>
        settle(a, b, 40000, 'received', { clientId: crypto.randomUUID(), ...(grouped ? { groupId: flat } : {}) }),
      ),
    );
    for (let waiting = 0; waiting < 2; ) {
      await new Promise((r) => setTimeout(r, 20));
      const [row] = await sql(`select count(*)::int as n from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'`);
      waiting = row!.n as number;
    }
    await holder.query('commit');
    await holder.end();
    expect((await both).map((r) => r.status).sort()).toEqual([201, 400]);
    expect(await stored(a)).toBe(1);
    expect(await parts(a, b)).toEqual([]);
  });

  it.each(['group row', 'whole settle-up'])('deleting a %s removes every part; the push names the settle-up', async (what) => {
    const { a, b, flat, trip } = await mixed();
    const id = (await settle(a, b, 40000, 'received')).body.id as string;
    const row = what === 'group row' ? ((await history(a, `groupId=${trip}`))[0]!.id as string) : id;
    jobs.length = 0;
    expect((await send('delete', `/v1/settlements/${row}`, b)).status).toBe(204);
    expect(jobs).toHaveLength(1);
    expect(jobs[0]!.msg.body).toBe('Ben removed a ₹400 settle-up');
    expect(jobs[0]!.msg.data).toEqual({ kind: 'settlement', settlementId: id });
    expect(await parts(a, b)).toEqual([
      [flat, 50000],
      [trip, -20000],
      [null, 10000],
    ]);
    expect((await send('get', `/v1/settlements/${id}`, a)).body).toMatchObject({ deleted: true, paise: 40000 });
    expect(await history(a, `withUserId=${b.id}`)).toEqual([]);
    expect((await send('delete', `/v1/settlements/${id}`, a)).status).toBe(404);
  });

  it('shows a group mate only the part in their group', async () => {
    const [a, b] = await pair();
    const [c] = await pair();
    const g = await group('Three', a, b, c);
    await owes(b, a, 5000, g);
    await owes(b, a, 1000);
    const id = (await settle(a, b, 6000, 'received')).body.id as string;
    const seen = await send('get', `/v1/settlements/${id}`, c);
    expect(seen.body).toMatchObject({ paise: 5000, groupId: g, direction: null, withUserId: null });
  });

  it('still lists the other parts when the row standing for the settle-up is gone', async () => {
    const { a, b } = await mixed();
    const id = (await settle(a, b, 40000, 'received')).body.id as string;
    await sql('delete from settlements where id = ?', [id]);
    expect(await history(a, `withUserId=${b.id}`)).toHaveLength(2);
  });
});

describe('balances that read as ₹0 (#257)', () => {
  const nets = async (me: User) => ((await send('get', '/v1/balances', me)).body as { netPaise: number }[]).map((b) => b.netPaise);
  const summary = async (me: User) => (await send('get', '/v1/balances/summary?month=2026-12', me)).body as Record<string, number>;

  it('hides a balance under 50 paise from both people, and shows one of 50', async () => {
    const [a, b] = await pair();
    await owes(b, a, 10049);
    await settle(b, a, 10000, 'paid');
    expect(await nets(a)).toEqual([]);
    expect(await nets(b)).toEqual([]);
    expect(await parts(a, b)).toEqual([]);
    expect(await summary(a)).toMatchObject({ owedToYouPaise: 0, youOwePaise: 0 });
    expect((await settle(a, b, 0, 'received')).status).toBe(400);
    // The paise are kept: they count again with the next split.
    await owes(b, a, 101);
    expect(await nets(a)).toEqual([150]);
    await settle(b, a, 100, 'paid');
    expect(await nets(a)).toEqual([50]);
  });

  it('settles parts that cancel out but for a few paise with no money', async () => {
    const [a, b] = await pair();
    await owes(b, a, 30020, await group('Flat', a, b));
    await owes(a, b, 30000, await group('Trip', a, b));
    expect((await send('get', '/v1/balances/breakdown', a)).body).toMatchObject([{ netPaise: 0, parts: [{ netPaise: 30020 }, { netPaise: -30000 }] }]);
    expect((await settle(a, b, 0, 'received')).body).toMatchObject({ paise: 0 });
    expect((await send('get', '/v1/balances/breakdown', a)).body).toEqual([]);
  });

  it('keeps small parts that add up to a real balance', async () => {
    const [a, b] = await pair();
    for (const name of ['One', 'Two']) {
      const g = await group(name, a, b);
      await owes(b, a, 140, g);
      await settle(b, a, 100, 'paid', { groupId: g });
    }
    expect((await send('get', '/v1/balances/breakdown', a)).body).toMatchObject([{ netPaise: 80, parts: [{ netPaise: 40 }, { netPaise: 40 }] }]);
  });

  it('lets someone leave a group with a few paise open', async () => {
    const [a, b] = await pair();
    const g = await group('Flat', a, b);
    await owes(b, a, 10033, g);
    expect((await send('delete', `/v1/groups/${g}/members/${b.id}`, b)).status).toBe(409);
    await settle(b, a, 10000, 'paid', { groupId: g });
    expect((await send('delete', `/v1/groups/${g}/members/${b.id}`, b)).status).toBe(204);
  });
});

describe('the least a split can be (#257)', () => {
  const save = (a: User, paise: number, shares: [User, number][]) =>
    send('post', '/v1/splits', a, { paise, payerUserId: a.id, shares: shares.map(([u, p]) => ({ userId: u.id, paise: p })) });

  it('refuses a split or an owed share under ₹1', async () => {
    const [a, b] = await pair();
    for (const res of [await save(a, 99, [[b, 99]]), await save(a, 150, [[a, 75], [b, 75]])]) {
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('split_too_small');
    }
    // What the payer keeps is owed to nobody.
    expect((await save(a, 150, [[a, 50], [b, 100]])).status).toBe(201);
  });

  it('still takes a new note on an older, smaller split', async () => {
    const [a, b] = await pair();
    const { id } = (await save(a, 200, [[a, 100], [b, 100]])).body as { id: string };
    await sql('update splits set paise = 100 where id = ?', [id]);
    await sql('update split_shares set paise = 50 where split_id = ?', [id]);
    const patch = async (body: object) =>
      (await request(app).patch(`/v1/splits/${id}`).set('Authorization', `Bearer ${await signAccessToken(db.config, a.id)}`).send(body)).status;
    const same = { paise: 100, shares: [{ userId: a.id, paise: 50 }, { userId: b.id, paise: 50 }] };
    expect(await patch({ ...same, note: 'Tea' })).toBe(200);
    // The app leaves out a share of nothing, which an older split may have.
    const c = await createUser(db.orm.em.fork(), { name: 'Cy' });
    await sql('insert into split_shares (id, split_id, user_id, paise, created_at, updated_at) values (gen_random_uuid(), ?, ?, 0, now(), now())', [id, c.id]);
    expect(await patch({ ...same, note: 'Tea for two' })).toBe(200);
    expect(await patch({ paise: 100, shares: [{ userId: a.id, paise: 40 }, { userId: b.id, paise: 60 }] })).toBe(400);
  });
});

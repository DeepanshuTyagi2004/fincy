import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

/** Audit #44: nobody who is out of a group is put back in debt there without knowing. */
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

type Id = string;
const sql = (query: string, params: unknown[] = []) => db.orm.em.fork().execute(query, params as never[]);
const send = async (method: 'get' | 'post' | 'patch' | 'delete', path: string, id: Id, body?: unknown) => {
  const r = request(app)[method](path).set('Authorization', `Bearer ${await signAccessToken(db.config, id)}`);
  return body === undefined ? r : r.send(body as object);
};

/** A group of three new people, seeded directly. */
async function trio(): Promise<{ gid: Id; a: Id; b: Id; c: Id }> {
  const ids: Id[] = [];
  for (let i = 0; i < 3; i++) ids.push((await createUser(db.orm.em.fork())).id);
  const [a, b, c] = ids as [Id, Id, Id];
  const em = db.orm.em.fork();
  const g = em.create(GroupSchema, { name: 'G', createdBy: a } as never);
  for (const user of ids) em.create(GroupMemberSchema, { group: g.id, user } as never);
  await em.flush();
  return { gid: g.id, a, b, c };
}

const shares = (entries: [Id, number][]) => entries.map(([userId, paise]) => ({ userId, paise }));
/** A split in the group, paid by `payer`; `parts` is who owes what. */
async function split(gid: Id, payer: Id, parts: [Id, number][]): Promise<Id> {
  const paise = parts.reduce((s, p) => s + p[1], 0);
  const res = await send('post', '/v1/splits', payer, { groupId: gid, paise, payerUserId: payer, shares: shares(parts) });
  expect(res.status).toBe(201);
  return res.body.id as Id;
}
const settle = (from: Id, to: Id, gid: Id | undefined, paise: number, direction: 'paid' | 'received' = 'paid') =>
  send('post', '/v1/settlements', from, { withUserId: to, paise, direction, ...(gid === undefined ? {} : { groupId: gid }) });
async function settled(from: Id, to: Id, gid: Id, paise: number): Promise<Id> {
  const res = await settle(from, to, gid, paise);
  expect(res.status).toBe(201);
  return res.body.id as Id;
}
const leave = async (gid: Id, who: Id) => expect((await send('delete', `/v1/groups/${gid}/members/${who}`, who)).status).toBe(204);
const rejoin = (gid: Id, who: Id) => sql('update group_members set left_at = null where group_id = ? and user_id = ?', [gid, who]);
/** Leaves without the balance check: an old account that already owes. */
const forceLeft = (gid: Id, who: Id) => sql('update group_members set left_at = now() where group_id = ? and user_id = ?', [gid, who]);

/** Everything the group holds that moves money. */
const books = async (gid: Id) => ({
  splits: await sql(
    `select s.id, s.paise, s.payer_id, s.deleted_at, s.updated_at, x.user_id, x.paise as share
       from splits s join split_shares x on x.split_id = s.id where s.group_id = ? order by s.id, x.user_id`,
    [gid],
  ),
  settlements: await sql('select id, paise, deleted_at from settlements where group_id = ? order by id', [gid]),
});

/** Runs `act`, which must be refused with `code` and leave the group's books as they were. */
async function refused(gid: Id, act: () => Promise<{ status: number; body: { error?: string } }>, code = 'left_member_owes') {
  const before = await books(gid);
  const res = await act();
  expect([res.status, res.body.error]).toEqual([409, code]);
  expect(await books(gid)).toEqual(before);
}

/** A paid 100 for A and C; C paid A back and left. */
async function settledAndLeft() {
  const t = await trio();
  const splitId = await split(t.gid, t.a, [[t.a, 5000], [t.c, 5000]]);
  const settlementId = await settled(t.c, t.a, t.gid, 5000);
  await leave(t.gid, t.c);
  return { ...t, splitId, settlementId };
}

describe('deleting a settle-up', () => {
  it('is refused when it would bring back the debt of someone who left, whoever asks', async () => {
    const t = await settledAndLeft();
    await refused(t.gid, () => send('delete', `/v1/settlements/${t.settlementId}`, t.a));
    await refused(t.gid, () => send('delete', `/v1/settlements/${t.settlementId}`, t.c));
  });

  it('is refused for someone who was removed, and goes through once they are back', async () => {
    const t = await trio();
    await split(t.gid, t.a, [[t.a, 5000], [t.c, 5000]]);
    const id = await settled(t.c, t.a, t.gid, 5000);
    expect((await send('delete', `/v1/groups/${t.gid}/members/${t.c}`, t.a)).status).toBe(204);
    await refused(t.gid, () => send('delete', `/v1/settlements/${id}`, t.a));
    await rejoin(t.gid, t.c);
    expect((await send('delete', `/v1/settlements/${id}`, t.a)).status).toBe(204);
  });

  it('is refused for a whole divided settle-up when one of its groups holds such a debt', async () => {
    const first = await trio();
    const { a, c } = first;
    await split(first.gid, a, [[a, 5000], [c, 5000]]);
    const second = await send('post', '/v1/groups', a, { name: 'H', memberUserIds: [] });
    const gid2 = second.body.id as Id;
    await sql('insert into group_members (id, created_at, updated_at, group_id, user_id) values (?, now(), now(), ?, ?)', [crypto.randomUUID(), gid2, c]);
    await split(gid2, a, [[a, 1000], [c, 1000]]);
    const res = await settle(c, a, undefined, 6000);
    expect(res.status).toBe(201);
    await leave(gid2, c);
    const rows = () => sql('select count(*) as n from settlements where deleted_at is null and user_id = ?', [c]);
    const before = await rows();
    const del = await send('delete', `/v1/settlements/${res.body.id}`, a);
    expect([del.status, del.body.error]).toEqual([409, 'left_member_owes']);
    expect(await rows()).toEqual(before);
  });

  it('is refused in a deleted group, with its own code', async () => {
    const t = await trio();
    await split(t.gid, t.a, [[t.a, 5000], [t.c, 5000]]);
    const id = await settled(t.c, t.a, t.gid, 5000);
    expect((await send('delete', `/v1/groups/${t.gid}`, t.a)).status).toBe(204);
    await refused(t.gid, () => send('delete', `/v1/settlements/${id}`, t.a), 'deleted_group_owes');
  });
});

describe('editing a split', () => {
  const patch = (splitId: Id, who: Id, paise: number, parts: [Id, number][], extra: Record<string, unknown> = {}) =>
    send('patch', `/v1/splits/${splitId}`, who, { paise, shares: shares(parts), ...extra });

  it('is refused when the amount or their share goes up', async () => {
    const t = await settledAndLeft();
    await refused(t.gid, () => patch(t.splitId, t.a, 12000, [[t.a, 6000], [t.c, 6000]]));
    await refused(t.gid, () => patch(t.splitId, t.a, 10000, [[t.a, 4000], [t.c, 6000]]));
  });

  it('is refused when a new payer would be owed by them, though their total stays the same', async () => {
    const t = await settledAndLeft();
    await refused(t.gid, () => send('patch', `/v1/splits/${t.splitId}`, t.a, { payerUserId: t.b }));
  });

  it('is refused when they paid it and were paid back, and it shrinks or moves to another payer', async () => {
    const t = await trio();
    const id = await split(t.gid, t.c, [[t.a, 5000], [t.c, 5000]]);
    await settled(t.a, t.c, t.gid, 5000);
    await leave(t.gid, t.c);
    await refused(t.gid, () => patch(id, t.a, 8000, [[t.a, 4000], [t.c, 4000]]));
    await refused(t.gid, () => send('patch', `/v1/splits/${id}`, t.a, { payerUserId: t.b }));
  });

  it('goes through when it does not put them in debt: note, date, photos, their share down or gone', async () => {
    const t = await settledAndLeft();
    for (const body of [{ note: 'Dinner' }, { occurredOn: '2026-12-10' }, { fileIds: [] }]) {
      expect((await send('patch', `/v1/splits/${t.splitId}`, t.b, body)).status).toBe(200);
    }
    expect((await patch(t.splitId, t.a, 10000, [[t.a, 6000], [t.c, 4000]])).status).toBe(200);
    expect((await patch(t.splitId, t.a, 10000, [[t.a, 10000]])).status).toBe(200);
  });

  it('lets an old debt shrink and refuses a bigger one, and allows both once they are back', async () => {
    const t = await trio();
    const id = await split(t.gid, t.a, [[t.a, 5000], [t.c, 5000]]);
    await forceLeft(t.gid, t.c);
    await refused(t.gid, () => patch(id, t.a, 11000, [[t.a, 5000], [t.c, 6000]]));
    expect((await patch(id, t.a, 9000, [[t.a, 5000], [t.c, 4000]])).status).toBe(200);
    await rejoin(t.gid, t.c);
    expect((await patch(id, t.a, 11000, [[t.a, 5000], [t.c, 6000]])).status).toBe(200);
  });
});

describe('deleting a split', () => {
  it('is refused when they paid it and were paid back, and nothing is written', async () => {
    const t = await trio();
    const id = await split(t.gid, t.c, [[t.a, 5000], [t.c, 5000]]);
    await settled(t.a, t.c, t.gid, 5000);
    await leave(t.gid, t.c);
    await refused(t.gid, () => send('delete', `/v1/splits/${id}`, t.a));
  });

  it('goes through when it only makes them owed', async () => {
    const t = await settledAndLeft();
    expect((await send('delete', `/v1/splits/${t.splitId}`, t.a)).status).toBe(204);
  });
});

describe('a new settle-up', () => {
  it('is refused when money recorded to someone who left would leave them owing', async () => {
    const t = await settledAndLeft();
    await refused(t.gid, () => settle(t.a, t.c, t.gid, 100));
    await refused(t.gid, () => settle(t.b, t.c, t.gid, 100));
  });

  it('pays off what they are owed, never more', async () => {
    const t = await trio();
    await split(t.gid, t.c, [[t.a, 5000], [t.c, 5000]]);
    await forceLeft(t.gid, t.c);
    await refused(t.gid, () => settle(t.a, t.c, t.gid, 5001));
    expect((await settle(t.a, t.c, t.gid, 5000)).status).toBe(201);
  });

  it('still takes money from them', async () => {
    const t = await settledAndLeft();
    expect((await settle(t.a, t.c, t.gid, 100, 'received')).status).toBe(201);
  });
});

describe('at the same time', () => {
  it('lets only one of two changes through when together they would leave them owing', async () => {
    const t = await trio();
    // C is owed 50. Deleting the split alone, or paying C alone, leaves C owing nothing.
    const id = await split(t.gid, t.c, [[t.a, 5000], [t.c, 5000]]);
    await forceLeft(t.gid, t.c);
    const requests: ReturnType<typeof send>[] = [];
    const start = async (request: ReturnType<typeof send>) => {
      requests.push(request);
      void request.then(() => undefined);
      await new Promise((resolve) => setTimeout(resolve, 500));
    };
    await db.orm.em.fork().transactional(async (em) => {
      // Holds the settle-up after its own check and before it is saved.
      await em.execute('lock table settlements in exclusive mode');
      await start(settle(t.a, t.c, t.gid, 5000));
      await start(send('delete', `/v1/splits/${id}`, t.b));
    });
    const [paid, deleted] = await Promise.all(requests);
    expect([paid!.status, deleted!.status, deleted!.body.error]).toEqual([201, 409, 'left_member_owes']);
    expect((await send('get', '/v1/balances', t.c)).body).toEqual([]);
  });

  it('refuses a split whose person left while it was being saved, and counts nothing', async () => {
    const t = await trio();
    const holder = db.orm.em.fork();
    let pending: ReturnType<typeof send> | undefined;
    await holder.transactional(async (em) => {
      await em.execute('select 1 from groups where id = ? for update', [t.gid] as never[]);
      await em.execute('update group_members set left_at = now() where group_id = ? and user_id = ?', [t.gid, t.c] as never[]);
      // The save still sees them as a member, then waits for the group.
      pending = send('post', '/v1/splits', t.a, { groupId: t.gid, paise: 100, payerUserId: t.a, shares: shares([[t.c, 100]]) });
      void pending.then(() => undefined);
      await new Promise((resolve) => setTimeout(resolve, 500));
    });
    const res = await pending!;
    expect([res.status, res.body.error]).toEqual([409, 'left_member_owes']);
    expect((await books(t.gid)).splits).toEqual([]);
    expect(await sql('select count from split_counters where user_id = ?', [t.a])).toEqual([]);
  });
});

import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
const clock = new Date('2026-12-12T06:00:00Z');
const entitlements: EntitlementPort = { ...noPremium, isPremium: async () => true };
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({ orm: db.orm, config: db.config, deps: { splits: { entitlements, now: () => clock } } });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

const auth = async (id: string) => `Bearer ${await signAccessToken(db.config, id)}`;
const user = () => createUser(db.orm.em.fork());
const send = async (method: 'get' | 'post' | 'patch' | 'delete', path: string, id: string, body?: unknown) => {
  const r = request(app)[method](path).set('Authorization', await auth(id));
  return body === undefined ? r : r.send(body as object);
};
async function group(...users: { id: string }[]) {
  const em = db.orm.em.fork();
  const g = em.create(GroupSchema, { name: 'G', createdBy: users[0]!.id } as never);
  for (const u of users) em.create(GroupMemberSchema, { group: g.id, user: u.id } as never);
  await em.flush();
  return g.id;
}
/** `payer` pays 100.00 split evenly with `other`: `other` owes `payer` 50.00. */
async function owe(gid: string, payer: string, other: string) {
  const res = await send('post', '/v1/splits', payer, {
    groupId: gid,
    paise: 10000,
    payerUserId: payer,
    shares: [
      { userId: payer, paise: 5000 },
      { userId: other, paise: 5000 },
    ],
  });
  expect(res.status).toBe(201);
  return res.body as { id: string };
}
async function settle(gid: string, from: string, to: string) {
  const res = await send('post', '/v1/settlements', from, { withUserId: to, groupId: gid, paise: 5000, direction: 'paid' });
  expect(res.status).toBe(201);
}
const groupsOf = async (id: string) => (await send('get', '/v1/groups', id)).body as { id: string; memberCount: number; photoFileId: string | null }[];

describe('rename and photo', () => {
  it('any member renames the group', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const res = await send('patch', `/v1/groups/${gid}`, b.id, { name: '  Goa trip  ' });
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ id: gid, name: 'Goa trip', photoFileId: null });
    expect((await send('get', `/v1/groups/${gid}`, a.id)).body.name).toBe('Goa trip');
  });

  it('sets and clears photoFileId, returned in the list and detail', async () => {
    const a = await user();
    const gid = await group(a);
    // A real upload row (the files task validates ownership; bytes are not read here).
    const photo = crypto.randomUUID();
    await db.orm.em.fork().execute(
      "insert into files (id, created_at, updated_at, owner_id, kind, storage_key, content_type, bytes) values (?, now(), now(), ?, 'group_photo', ?, 'image/png', 1)",
      [photo, a.id, `files/${photo}`] as never[],
    );
    expect((await send('patch', `/v1/groups/${gid}`, a.id, { photoFileId: photo })).body).toMatchObject({ name: 'G', photoFileId: photo });
    expect((await groupsOf(a.id))[0]).toMatchObject({ id: gid, photoFileId: photo });
    expect((await send('patch', `/v1/groups/${gid}`, a.id, { photoFileId: null })).body.photoFileId).toBeNull();
  });

  it('non-member rename gives 404', async () => {
    const a = await user();
    const outsider = await user();
    const gid = await group(a);
    expect((await send('patch', `/v1/groups/${gid}`, outsider.id, { name: 'X' })).status).toBe(404);
    expect((await send('patch', '/v1/groups/not-a-uuid', a.id, { name: 'X' })).status).toBe(404);
  });

  it('rejects bad names, empty bodies and unknown fields', async () => {
    const a = await user();
    const gid = await group(a);
    for (const bad of [{ name: '   ' }, { name: 'x'.repeat(61) }, {}, { other: 1 }, { photoFileId: 'nope' }]) {
      expect((await send('patch', `/v1/groups/${gid}`, a.id, bad)).status, JSON.stringify(bad)).toBe(400);
    }
  });
});

describe('remove and leave', () => {
  it('remove settled member: they lose access and memberCount drops', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const res = await send('delete', `/v1/groups/${gid}/members/${b.id}`, a.id);
    expect(res.status).toBe(204);
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(404);
    expect(await groupsOf(b.id)).toEqual([]);
    expect((await groupsOf(a.id))[0]!.memberCount).toBe(1);
    const detail = await send('get', `/v1/groups/${gid}`, a.id);
    expect(detail.body.members.map((m: { userId: string }) => m.userId)).toEqual([a.id]);
  });

  it('remove member with balance gives 409 balance_not_settled', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    await owe(gid, a.id, b.id);
    for (const [caller, target] of [
      [a.id, b.id],
      [b.id, a.id],
      [b.id, b.id],
    ] as const) {
      const res = await send('delete', `/v1/groups/${gid}/members/${target}`, caller);
      expect(res.status).toBe(409);
      expect(res.body.error).toBe('balance_not_settled');
    }
    await settle(gid, b.id, a.id);
    expect((await send('delete', `/v1/groups/${gid}/members/${b.id}`, a.id)).status).toBe(204);
  });

  it('leave self works when settled', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    await owe(gid, a.id, b.id);
    await settle(gid, b.id, a.id);
    expect((await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id)).status).toBe(204);
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(404);
    expect((await send('get', `/v1/groups/${gid}`, a.id)).status).toBe(200);
  });

  it('last member leaving deletes the group', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id);
    expect((await groupsOf(a.id)).map((g) => g.id)).toEqual([gid]);
    expect((await send('delete', `/v1/groups/${gid}/members/${a.id}`, a.id)).status).toBe(204);
    expect(await groupsOf(a.id)).toEqual([]);
    expect((await send('get', `/v1/groups/${gid}`, a.id)).status).toBe(404);
  });

  it('gives 404 for a non-member caller, a non-member target, a left member and a bad id', async () => {
    const a = await user();
    const b = await user();
    const outsider = await user();
    const gid = await group(a, b);
    expect((await send('delete', `/v1/groups/${gid}/members/${b.id}`, outsider.id)).status).toBe(404);
    expect((await send('delete', `/v1/groups/${gid}/members/${outsider.id}`, a.id)).status).toBe(404);
    expect((await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id)).status).toBe(204);
    expect((await send('delete', `/v1/groups/${gid}/members/${b.id}`, a.id)).status).toBe(404);
    expect((await send('delete', `/v1/groups/${gid}/members/nope`, a.id)).status).toBe(404);
    expect((await send('delete', `/v1/groups/${crypto.randomUUID()}/members/${a.id}`, a.id)).status).toBe(404);
  });

  it('a removed member can no longer be added, invited from, or settled with in the group', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id);
    expect((await send('post', `/v1/groups/${gid}/invites`, b.id)).status).toBe(404);
    // Someone who was a member can still be settled with (old debts), but a stranger cannot.
    const settlement = await send('post', '/v1/settlements', a.id, { withUserId: b.id, groupId: gid, paise: 100, direction: 'paid' });
    expect(settlement.status).toBe(201);
    const outsider = await user();
    const refused = await send('post', '/v1/settlements', a.id, { withUserId: outsider.id, groupId: gid, paise: 100, direction: 'paid' });
    expect(refused.status).toBe(403);
    const split = await send('post', '/v1/splits', a.id, {
      groupId: gid,
      paise: 100,
      payerUserId: a.id,
      shares: [
        { userId: a.id, paise: 50 },
        { userId: b.id, paise: 50 },
      ],
    });
    expect(split.status).toBe(400);
    expect(split.body.error).toBe('invalid_members');
  });
});

describe('delete group', () => {
  it('delete group with open balance gives 409', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    await owe(gid, a.id, b.id);
    const res = await send('delete', `/v1/groups/${gid}`, a.id);
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('balance_not_settled');
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(200);
  });

  it('delete settled group removes it for all members', async () => {
    const a = await user();
    const b = await user();
    const outsider = await user();
    const gid = await group(a, b);
    await owe(gid, a.id, b.id);
    await settle(gid, b.id, a.id);
    expect((await send('delete', `/v1/groups/${gid}`, outsider.id)).status).toBe(404);
    expect((await send('delete', `/v1/groups/${gid}`, b.id)).status).toBe(204);
    for (const u of [a, b]) {
      expect(await groupsOf(u.id)).toEqual([]);
      expect((await send('get', `/v1/groups/${gid}`, u.id)).status).toBe(404);
    }
    expect((await send('delete', `/v1/groups/${gid}`, a.id)).status).toBe(404);
    expect((await send('delete', '/v1/groups/nope', a.id)).status).toBe(404);
  });

  it('a deleted group cannot be joined by its old code', async () => {
    const a = await user();
    const joiner = await user();
    const gid = await group(a);
    const code = (await send('post', `/v1/groups/${gid}/invites`, a.id)).body.code as string;
    expect((await send('delete', `/v1/groups/${gid}`, a.id)).status).toBe(204);
    const res = await send('post', '/v1/groups/join', joiner.id, { code });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('invite_invalid');
  });
});

describe('rejoin and connection', () => {
  it('removed member can rejoin by code and old splits are still listed', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const old = await owe(gid, a.id, b.id);
    await settle(gid, b.id, a.id);
    const code = (await send('post', `/v1/groups/${gid}/invites`, a.id)).body.code as string;
    await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id);
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(404);

    const joined = await send('post', '/v1/groups/join', b.id, { code });
    expect(joined.status).toBe(200);
    expect(joined.body.members.map((m: { userId: string }) => m.userId).sort()).toEqual([a.id, b.id].sort());
    expect(joined.body.expenses.map((e: { id: string }) => e.id)).toContain(old.id);
    expect((await groupsOf(b.id))[0]!.memberCount).toBe(2);
    // Repeat join by a current member is still a no-op.
    expect((await send('post', '/v1/groups/join', b.id, { code })).status).toBe(200);
    expect(await db.orm.em.fork().count(GroupMemberSchema, { group: gid, user: b.id })).toBe(1);
  });

  it('a left member does not count against the 50-member cap', async () => {
    const a = await user();
    const gid = await group(a);
    const em = db.orm.em.fork();
    const others = [];
    for (let i = 0; i < 49; i++) others.push(await createUser(em));
    for (const u of others) em.create(GroupMemberSchema, { group: gid, user: u.id } as never);
    await em.flush();
    const late = await user();
    const code = (await send('post', `/v1/groups/${gid}/invites`, a.id)).body.code as string;
    expect((await send('post', '/v1/groups/join', late.id, { code })).status).toBe(409);
    expect((await send('delete', `/v1/groups/${gid}/members/${others[0]!.id}`, others[0]!.id)).status).toBe(204);
    expect((await send('post', '/v1/groups/join', late.id, { code })).status).toBe(200);
  });

  it('removed member is not connected for non-group splits unless another shared group exists', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const direct = (payer: string, other: string) => ({
      paise: 100,
      payerUserId: payer,
      shares: [
        { userId: payer, paise: 50 },
        { userId: other, paise: 50 },
      ],
    });
    expect((await send('post', '/v1/splits', a.id, direct(a.id, b.id))).status).toBe(201);
    const [owed] = (await send('get', '/v1/balances', a.id)).body as { userId: string }[];
    expect(owed!.userId).toBe(b.id);
    // The direct split sits outside the group balance, so the group is already settled.
    await send('post', '/v1/settlements', b.id, { withUserId: a.id, paise: 50, direction: 'paid' });
    await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id);
    const res = await send('post', '/v1/splits', a.id, direct(a.id, b.id));
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('not_connected');

    const second = await group(a, b);
    expect(second).not.toBe(gid);
    expect((await send('post', '/v1/splits', a.id, direct(a.id, b.id))).status).toBe(201);
  });
});

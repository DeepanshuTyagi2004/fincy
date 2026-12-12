import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { REINVITE_COOLDOWN_MS } from '../../../src/modules/splits/member-invites.service.js';
import { ConnectionSchema, GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
let clock = new Date('2026-12-12T06:00:00Z');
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
const user = (overrides: Record<string, unknown> = {}) => createUser(db.orm.em.fork(), overrides);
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
const connect = async (x: { id: string }, y: { id: string }) => {
  const [a, b] = [x.id, y.id].sort() as [string, string];
  const em = db.orm.em.fork();
  em.create(ConnectionSchema, { userA: a, userB: b } as never);
  await em.flush();
};
const sql = async (q: string, params: unknown[] = []) => db.orm.em.fork().execute(q, params as never[]);
const two = (payer: string, other: string, extra: Record<string, unknown> = {}) => ({
  paise: 10000,
  payerUserId: payer,
  shares: [
    { userId: payer, paise: 5000 },
    { userId: other, paise: 5000 },
  ],
  ...extra,
});

describe('GET /v1/people', () => {
  it('lists connections, current group-mates and balance counterparts; not self, left members or deleted users', async () => {
    const me = await user();
    const connected = await user({ name: 'Conn' });
    const mate = await user({ name: 'Mate' });
    const left = await user({ name: 'Left' });
    const gone = await user({ name: 'Gone' });
    const stranger = await user();
    const owed = await user({ name: 'Owed' });
    await connect(me, connected);
    await connect(me, gone);
    await sql('update users set deleted_at = now() where id = ?', [gone.id]);
    const gid = await group(me, mate, left);
    await sql('update group_members set left_at = now() where group_id = ? and user_id = ?', [gid, left.id]);
    // A balance with someone who is neither connected nor in a live group any more.
    const solo = await group(me, owed);
    await send('post', '/v1/splits', owed.id, { ...two(owed.id, me.id), groupId: solo });
    await sql('update group_members set left_at = now() where group_id = ? and user_id = ?', [solo, owed.id]);
    const res = await send('get', '/v1/people', me.id);
    expect(res.status).toBe(200);
    expect(res.body.map((p: { name: string }) => p.name)).toEqual(['Conn', 'Mate', 'Owed']);
    expect(Object.keys(res.body[0]).sort()).toEqual(['name', 'orbHue', 'userId']);
    expect(res.body.map((p: { userId: string }) => p.userId)).not.toContain(stranger.id);
    // With no balance at all the connection alone is enough.
    expect((await send('get', '/v1/people', connected.id)).body.map((p: { userId: string }) => p.userId)).toEqual([me.id]);
    expect((await request(app).get('/v1/people')).status).toBe(401);
  });
});

describe('GET /v1/groups/:id pendingInvites', () => {
  it('lists pending invitees only', async () => {
    const a = await user();
    const b = await user({ name: 'Bee' });
    const c = await user();
    const made = await send('post', '/v1/groups', a.id, { name: 'T', memberUserIds: [b.id, c.id] });
    const incoming = (await send('get', '/v1/invites', c.id)).body.incoming as { id: string }[];
    await send('post', `/v1/invites/${incoming[0]!.id}/reject`, c.id);
    const res = await send('get', `/v1/groups/${made.body.id}`, a.id);
    expect(res.body.pendingInvites).toEqual([{ inviteId: expect.any(String), userId: b.id, name: 'Bee', orbHue: expect.any(String) }]);
  });
});

describe('pendingInvites and deleted accounts', () => {
  it('hides an invitee whose account was deleted', async () => {
    const a = await user();
    const b = await user({ name: 'Bee' });
    const made = await send('post', '/v1/groups', a.id, { name: 'T', memberUserIds: [b.id] });
    await db.orm.em.fork().execute('update users set deleted_at = now() where id = ?', [b.id] as never[]);
    const res = await send('get', `/v1/groups/${made.body.id}`, a.id);
    expect(res.body.pendingInvites).toEqual([]);
  });
});

describe('edit validation only on a real change', () => {
  it('a note edit works after a share holder left the group or deleted their account', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const gid = await group(a, b, c);
    const made = await send('post', '/v1/splits', a.id, {
      groupId: gid,
      paise: 9000,
      payerUserId: a.id,
      shares: [a.id, b.id, c.id].map((id) => ({ userId: id, paise: 3000 })),
    });
    await sql('update group_members set left_at = now() where group_id = ? and user_id = ?', [gid, c.id]);
    await sql('update users set deleted_at = now() where id = ?', [b.id]);
    expect((await send('patch', `/v1/splits/${made.body.id}`, a.id, { note: 'late' })).status).toBe(200);
    const same = await send('patch', `/v1/splits/${made.body.id}`, a.id, { paise: 9000, payerUserId: a.id, shares: made.body.shares });
    expect(same.status).toBe(200);
    const regroup = await send('patch', `/v1/splits/${made.body.id}`, a.id, {
      paise: 9000,
      shares: [
        { userId: a.id, paise: 1000 },
        { userId: b.id, paise: 4000 },
        { userId: c.id, paise: 4000 },
      ],
    });
    expect(regroup.status).toBe(200);
    const outsider = await user();
    const bad = await send('patch', `/v1/splits/${made.body.id}`, a.id, {
      paise: 9000,
      shares: [
        { userId: a.id, paise: 4500 },
        { userId: outsider.id, paise: 4500 },
      ],
    });
    expect(bad.status).toBe(400);
    expect(bad.body.error).toBe('invalid_members');
  });

  it('one to one: a deleted account stays on the split, a new unconnected person is refused', async () => {
    const a = await user();
    const b = await user();
    await connect(a, b);
    const made = await send('post', '/v1/splits', a.id, two(a.id, b.id));
    await sql('update users set deleted_at = now() where id = ?', [b.id]);
    expect((await send('patch', `/v1/splits/${made.body.id}`, a.id, { note: 'x', occurredOn: '2026-12-11' })).status).toBe(200);
    const stranger = await user();
    const swap = await send('patch', `/v1/splits/${made.body.id}`, a.id, {
      paise: 10000,
      shares: [
        { userId: a.id, paise: 5000 },
        { userId: stranger.id, paise: 5000 },
      ],
    });
    expect(swap.status).toBe(403);
  });
});

describe('cooldown after a cancel', () => {
  it('the inviter cancelling waits 24 h; another member cancelling does not', async () => {
    const a = await user();
    const b = await user();
    const m = await user();
    const other = await user();
    const gid = (await send('post', '/v1/groups', a.id, { name: 'T', memberUserIds: [b.id] })).body.id as string;
    const incoming = async (id: string) => ((await send('get', '/v1/invites', id)).body.incoming as { id: string }[])[0]!.id;
    await send('delete', `/v1/invites/${await incoming(b.id)}`, a.id);
    const soon = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id });
    expect(soon.status).toBe(409);
    expect(soon.body.error).toBe('reinvite_too_soon');
    const real = clock;
    clock = new Date(real.getTime() + REINVITE_COOLDOWN_MS + 1000);
    try {
      expect((await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id })).status).toBe(201);
    } finally {
      clock = real;
    }
    await sql('insert into group_members (id, created_at, updated_at, group_id, user_id) values (gen_random_uuid(), now(), now(), ?, ?)', [gid, m.id]);
    const made = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: other.id });
    await send('delete', `/v1/invites/${made.body.id}`, m.id);
    expect((await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: other.id })).status).toBe(201);
  });
});

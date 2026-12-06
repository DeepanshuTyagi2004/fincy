import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import {
  INVITE_ALPHABET,
  INVITE_TTL_MS,
  MAX_GROUP_MEMBERS,
  MAX_INVITE_JOINS,
  createInvite,
  generateInviteCode,
} from '../../../src/modules/splits/invites.service.js';
import { GroupInviteSchema, GroupMemberSchema } from '../../../src/modules/splits/splits.entity.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
let clock = new Date('2026-12-06T06:00:00Z');
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({ orm: db.orm, config: db.config, deps: { splits: { now: () => clock } } });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

const auth = async (id: string) => `Bearer ${await signAccessToken(db.config, id)}`;
const user = () => createUser(db.orm.em.fork());
async function send(method: 'post' | 'get' | 'delete', path: string, id: string, body?: object) {
  const r = request(app)[method](path).set('Authorization', await auth(id));
  return body ? r.send(body) : r;
}
async function groupWith(owner: string) {
  const res = await send('post', '/v1/groups', owner, { name: 'Trip', memberUserIds: [] });
  return res.body.id as string;
}
async function invite(owner: string, gid: string) {
  const res = await send('post', `/v1/groups/${gid}/invites`, owner);
  return res.body as { code: string; expiresAt: string };
}
const memberCount = async (gid: string) => db.orm.em.fork().count(GroupMemberSchema, { group: gid });

describe('code generator', () => {
  it('uses only the unambiguous alphabet, 8 chars', () => {
    expect(INVITE_ALPHABET).not.toMatch(/[01OI]/);
    for (let i = 0; i < 200; i++) expect(generateInviteCode()).toMatch(/^[A-HJ-NP-Z2-9]{8}$/);
    expect(generateInviteCode(() => 0)).toBe('AAAAAAAA');
  });
});

describe('create invite', () => {
  it('returns code and a 7-day expiry', async () => {
    const a = await user();
    const gid = await groupWith(a.id);
    const res = await send('post', `/v1/groups/${gid}/invites`, a.id);
    expect(res.status).toBe(201);
    expect(res.body.code).toMatch(/^[A-HJ-NP-Z2-9]{8}$/);
    expect(res.body.expiresAt).toBe(new Date(clock.getTime() + INVITE_TTL_MS).toISOString());
  });
  it('a non-member gets 404, a bad id gets 404, no token gets 401', async () => {
    const a = await user();
    const out = await user();
    const gid = await groupWith(a.id);
    expect((await send('post', `/v1/groups/${gid}/invites`, out.id)).status).toBe(404);
    expect((await send('post', '/v1/groups/nope/invites', a.id)).status).toBe(404);
    expect((await request(app).post(`/v1/groups/${gid}/invites`)).status).toBe(401);
  });
  it('retries on a code collision', async () => {
    const a = await user();
    const gid = await groupWith(a.id);
    const { code } = await invite(a.id, gid);
    const codes = [code, 'ZZZZZZZZ'];
    const em = db.orm.em.fork();
    const res = await createInvite(em, a.id, gid, clock, () => codes.shift()!);
    expect(res.code).toBe('ZZZZZZZZ');
  });
  it('rethrows other database errors', async () => {
    const a = await user();
    const gid = await groupWith(a.id);
    await expect(createInvite(db.orm.em.fork(), a.id, gid, clock, () => 'TOOLONGCODE')).rejects.toThrow();
  });
});

describe('join', () => {
  it('adds the member and returns GroupDetail', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupWith(a.id);
    const { code } = await invite(a.id, gid);
    const res = await send('post', '/v1/groups/join', b.id, { code: ` ${code.toLowerCase()} ` });
    expect(res.status).toBe(200);
    expect(res.body.id).toBe(gid);
    expect(res.body.members.map((m: { userId: string }) => m.userId).sort()).toEqual([a.id, b.id].sort());
    expect(Object.keys(res.body).sort()).toEqual(['balances', 'createdAt', 'expenses', 'id', 'members', 'name']);
  });
  it('is idempotent and does not use up the invite', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupWith(a.id);
    const { code } = await invite(a.id, gid);
    await send('post', '/v1/groups/join', b.id, { code });
    expect((await send('post', '/v1/groups/join', b.id, { code })).status).toBe(200);
    expect(await memberCount(gid)).toBe(2);
    const row = await db.orm.em.fork().findOneOrFail(GroupInviteSchema, { code });
    expect(row.joinCount).toBe(1);
  });
  it('a member opening their own invite is a no-op', async () => {
    const a = await user();
    const gid = await groupWith(a.id);
    const { code } = await invite(a.id, gid);
    expect((await send('post', '/v1/groups/join', a.id, { code })).status).toBe(200);
  });
  it('same 404 invite_invalid for unknown, expired, revoked', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupWith(a.id);
    const expired = await invite(a.id, gid);
    const revoked = await invite(a.id, gid);
    await send('delete', `/v1/groups/${gid}/invites/${revoked.code}`, a.id);
    clock = new Date(clock.getTime() + INVITE_TTL_MS);
    const live = await invite(a.id, gid);
    const bodies = [];
    for (const code of ['UNKNOWN2', expired.code, revoked.code]) {
      const res = await send('post', '/v1/groups/join', b.id, { code });
      expect(res.status).toBe(404);
      bodies.push({ ...res.body, correlationId: undefined });
    }
    expect(bodies[0]).toEqual(bodies[1]);
    expect(bodies[1]).toEqual(bodies[2]);
    expect(bodies[0].error).toBe('invite_invalid');
    expect((await send('post', '/v1/groups/join', b.id, { code: live.code })).status).toBe(200);
    clock = new Date('2026-12-06T06:00:00Z');
  });
  it('expiry boundary: valid 1 ms before, invalid at expiresAt', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const gid = await groupWith(a.id);
    const { code, expiresAt } = await invite(a.id, gid);
    clock = new Date(new Date(expiresAt).getTime() - 1);
    expect((await send('post', '/v1/groups/join', b.id, { code })).status).toBe(200);
    clock = new Date(expiresAt);
    expect((await send('post', '/v1/groups/join', c.id, { code })).status).toBe(404);
    clock = new Date('2026-12-06T06:00:00Z');
  });
  it('a bad body gets 400', async () => {
    const a = await user();
    expect((await send('post', '/v1/groups/join', a.id, {})).status).toBe(400);
    expect((await send('post', '/v1/groups/join', a.id, { code: 'ABCDEFGH', x: 1 })).status).toBe(400);
  });
  it('requires auth', async () => {
    expect((await request(app).post('/v1/groups/join').send({ code: 'ABCDEFGH' })).status).toBe(401);
  });
  it('joined member sees the splits and balances', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const made = await send('post', '/v1/groups', a.id, { name: 'Trip', memberUserIds: [c.id] });
    const gid = made.body.id as string;
    const sp = await send('post', '/v1/splits', a.id, {
      groupId: gid,
      paise: 1000,
      payerUserId: a.id,
      shares: [{ userId: a.id, paise: 500 }, { userId: c.id, paise: 500 }],
    });
    expect(sp.status).toBe(201);
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(404);
    const { code } = await invite(a.id, gid);
    const joined = await send('post', '/v1/groups/join', b.id, { code });
    expect(joined.body.expenses).toHaveLength(1);
    expect(joined.body.members).toHaveLength(3);
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(200);
    expect((await send('get', '/v1/groups', b.id)).body).toHaveLength(1);
    const own = await send('post', '/v1/splits', b.id, {
      groupId: gid,
      paise: 600,
      payerUserId: b.id,
      shares: [{ userId: b.id, paise: 300 }, { userId: a.id, paise: 300 }],
    });
    expect(own.status).toBe(201);
    expect((await send('get', '/v1/balances', b.id)).body).toEqual([expect.objectContaining({ userId: a.id, netPaise: 300 })]);
    expect((await send('get', `/v1/groups/${gid}`, a.id)).body.expenses).toHaveLength(2);
  });
});

describe('limits', () => {
  it('a code allows 20 joins; the 21st gets invite_invalid', async () => {
    const a = await user();
    const gid = await groupWith(a.id);
    const { code } = await invite(a.id, gid);
    const joiners = await Promise.all(Array.from({ length: MAX_INVITE_JOINS + 1 }, user));
    for (const j of joiners.slice(0, MAX_INVITE_JOINS)) {
      expect((await send('post', '/v1/groups/join', j.id, { code })).status).toBe(200);
    }
    const res = await send('post', '/v1/groups/join', joiners[MAX_INVITE_JOINS]!.id, { code });
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('invite_invalid');
  });
  it('group cap 50: 409 group_full', async () => {
    const a = await user();
    const gid = await groupWith(a.id);
    const em = db.orm.em.fork();
    for (let i = 0; i < MAX_GROUP_MEMBERS - 1; i++) {
      const u = await createUser(em);
      em.create(GroupMemberSchema, { group: gid, user: u.id } as never);
    }
    await em.flush();
    const { code } = await invite(a.id, gid);
    const late = await user();
    const res = await send('post', '/v1/groups/join', late.id, { code });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('group_full');
    expect(await memberCount(gid)).toBe(MAX_GROUP_MEMBERS);
  });
  it('concurrent joins cannot pass the cap', async () => {
    const a = await user();
    const gid = await groupWith(a.id);
    const em = db.orm.em.fork();
    for (let i = 0; i < MAX_GROUP_MEMBERS - 3; i++) {
      const u = await createUser(em);
      em.create(GroupMemberSchema, { group: gid, user: u.id } as never);
    }
    await em.flush();
    const { code } = await invite(a.id, gid);
    const three = await Promise.all([user(), user(), user()]);
    const results = await Promise.all(three.map((u) => send('post', '/v1/groups/join', u.id, { code })));
    expect(results.map((r) => r.status).sort()).toEqual([200, 200, 409]);
    expect(await memberCount(gid)).toBe(MAX_GROUP_MEMBERS);
  });
  it('rate limits joins per user', async () => {
    const a = await user();
    const probe = await user();
    for (let i = 0; i < 10; i++) {
      expect((await send('post', '/v1/groups/join', probe.id, { code: 'UNKNOWN2' })).status).toBe(404);
    }
    const res = await send('post', '/v1/groups/join', probe.id, { code: 'UNKNOWN2' });
    expect(res.status).toBe(429);
    expect(res.headers['retry-after']).toBeDefined();
    // another user is unaffected
    expect((await send('post', '/v1/groups/join', a.id, { code: 'UNKNOWN2' })).status).toBe(404);
  });
});

describe('revoke', () => {
  it('any member revokes; join then fails; second revoke is idempotent', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const gid = await groupWith(a.id);
    const { code } = await invite(a.id, gid);
    await send('post', '/v1/groups/join', b.id, { code });
    expect((await send('delete', `/v1/groups/${gid}/invites/${code.toLowerCase()}`, b.id)).status).toBe(204);
    expect((await send('delete', `/v1/groups/${gid}/invites/${code}`, a.id)).status).toBe(204);
    expect((await send('post', '/v1/groups/join', c.id, { code })).status).toBe(404);
  });
  it('non-member and unknown code and bad id get 404', async () => {
    const a = await user();
    const out = await user();
    const gid = await groupWith(a.id);
    const { code } = await invite(a.id, gid);
    expect((await send('delete', `/v1/groups/${gid}/invites/${code}`, out.id)).status).toBe(404);
    expect((await send('delete', `/v1/groups/${gid}/invites/NOSUCHCD`, a.id)).status).toBe(404);
    expect((await send('delete', `/v1/groups/x/invites/${code}`, a.id)).status).toBe(404);
  });
  it('a code of another group cannot be revoked through this group', async () => {
    const a = await user();
    const gid1 = await groupWith(a.id);
    const gid2 = await groupWith(a.id);
    const { code } = await invite(a.id, gid1);
    expect((await send('delete', `/v1/groups/${gid2}/invites/${code}`, a.id)).status).toBe(404);
  });
});

describe('deletion cleanup', () => {
  it('removes invites created by the deleted user, keeps others', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupWith(a.id);
    const mine = await invite(a.id, gid);
    const { code } = await invite(a.id, gid);
    await send('post', '/v1/groups/join', b.id, { code });
    const theirs = (await send('post', `/v1/groups/${gid}/invites`, b.id)).body as { code: string };
    const em = db.orm.em.fork();
    await em.transactional((tx) => cleanupDeletedAccount(tx, a.id));
    const left = (await db.orm.em.fork().find(GroupInviteSchema, { group: gid })).map((i) => i.code);
    expect(left).toEqual([theirs.code]);
    expect(left).not.toContain(mine.code);
  });
});

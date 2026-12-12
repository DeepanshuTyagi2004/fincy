import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { HttpError } from '../../../src/http/errors.js';
import { MAX_GROUP_MEMBERS } from '../../../src/modules/splits/invites.service.js';
import {
  REINVITE_COOLDOWN_MS,
  acceptInvite,
  insertPending,
  inviteToGroup,
  noInviteEvents,
  type InviteDto,
} from '../../../src/modules/splits/member-invites.service.js';
import { canReadFile } from '../../../src/modules/files/files.service.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { testDb, type TestDb } from '../../support/db.js';
import { addMember } from '../../support/groups.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
let clock = new Date('2026-12-12T06:00:00Z');
const sent: InviteDto[] = [];
const accepted: InviteDto[] = [];
const entitlements: EntitlementPort = { ...noPremium, isPremium: async () => true };
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({
    orm: db.orm,
    config: db.config,
    deps: {
      splits: {
        entitlements,
        now: () => clock,
        inviteEvents: { onInvite: (i) => void sent.push(i), onAccepted: (i) => void accepted.push(i) },
      },
    },
  });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

const auth = async (id: string) => `Bearer ${await signAccessToken(db.config, id)}`;
const user = (name?: string) => createUser(db.orm.em.fork(), name === undefined ? {} : { name });
const send = async (method: 'get' | 'post' | 'delete', path: string, id: string, body?: unknown) => {
  const r = request(app)[method](path).set('Authorization', await auth(id));
  return body === undefined ? r : r.send(body as object);
};
const sql = async (query: string, params: unknown[] = []) => (await db.orm.em.fork().execute(query, params as never[])) as Record<string, unknown>[];
const groupOf = async (owner: string, memberUserIds: string[] = [], name = 'Trip') =>
  (await send('post', '/v1/groups', owner, { name, memberUserIds })).body.id as string;
const members = async (gid: string) => (await sql('select user_id from group_members where group_id = ? and left_at is null', [gid])).map((r) => r.user_id);
const incoming = async (id: string) => (await send('get', '/v1/invites', id)).body.incoming as InviteDto[];
const outgoing = async (id: string) => (await send('get', '/v1/invites', id)).body.outgoing as InviteDto[];
const split = (payer: string, other: string) => ({
  paise: 1000,
  payerUserId: payer,
  shares: [
    { userId: payer, paise: 500 },
    { userId: other, paise: 500 },
  ],
});

describe('group invites', () => {
  it('creating a group with memberUserIds makes pending invites, not members', async () => {
    const a = await user('Asha');
    const b = await user();
    const c = await user();
    sent.length = 0;
    const gid = await groupOf(a.id, [b.id, c.id, a.id, b.id]);
    expect(await members(gid)).toEqual([a.id]);
    expect(sent.map((i) => i.invitee.userId).sort()).toEqual([b.id, c.id].sort());
    expect((await outgoing(a.id)).map((i) => i.invitee.userId).sort()).toEqual([b.id, c.id].sort());
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(404);
  });

  it('the invitee sees the incoming invite with the group name and inviter', async () => {
    const a = await user('Asha');
    const b = await user();
    const gid = await groupOf(a.id, [b.id], 'Goa');
    const [invite] = await incoming(b.id);
    expect(invite).toMatchObject({
      groupId: gid,
      groupName: 'Goa',
      groupPhotoFileId: null,
      status: 'pending',
      inviter: { userId: a.id, name: 'Asha' },
      invitee: { userId: b.id },
    });
    expect(await incoming(a.id)).toEqual([]);
  });

  it('accept makes a member and fires the hook; reject does not', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const gid = await groupOf(a.id, [b.id, c.id]);
    const [forB] = await incoming(b.id);
    const [forC] = await incoming(c.id);
    accepted.length = 0;
    const ok = await send('post', `/v1/invites/${forB!.id}/accept`, b.id);
    expect(ok.status).toBe(200);
    expect(ok.body.status).toBe('accepted');
    expect(accepted.map((i) => i.id)).toEqual([forB!.id]);
    const no = await send('post', `/v1/invites/${forC!.id}/reject`, c.id);
    expect(no.body.status).toBe('rejected');
    expect((await members(gid)).sort()).toEqual([a.id, b.id].sort());
    expect(await incoming(b.id)).toEqual([]);
    expect(await incoming(c.id)).toEqual([]);
    expect((await send('get', `/v1/groups/${gid}`, b.id)).status).toBe(200);
  });

  it('only the invitee can accept or reject; a settled invite is 404', async () => {
    const a = await user();
    const b = await user();
    const other = await user();
    await groupOf(a.id, [b.id]);
    const [invite] = await incoming(b.id);
    for (const who of [a.id, other.id]) {
      expect((await send('post', `/v1/invites/${invite!.id}/accept`, who)).status).toBe(404);
      expect((await send('post', `/v1/invites/${invite!.id}/reject`, who)).status).toBe(404);
    }
    expect((await send('post', `/v1/invites/${invite!.id}/accept`, b.id)).status).toBe(200);
    expect((await send('post', `/v1/invites/${invite!.id}/accept`, b.id)).status).toBe(404);
    expect((await send('post', `/v1/invites/${invite!.id}/reject`, b.id)).status).toBe(404);
    expect((await send('post', '/v1/invites/not-a-uuid/accept', b.id)).status).toBe(404);
  });

  it('a member invites by user id; the same pending invite is returned as is', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id);
    sent.length = 0;
    const first = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id });
    expect(first.status).toBe(201);
    expect(first.body).toMatchObject({ groupId: gid, status: 'pending', invitee: { userId: b.id } });
    const again = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id });
    expect(again.body.id).toBe(first.body.id);
    expect(sent).toHaveLength(1);
  });

  it('invite errors: non-member 404, self or unknown or deleted 400, already member 409', async () => {
    const a = await user();
    const b = await user();
    const outsider = await user();
    const gone = await user();
    await sql('update users set deleted_at = now() where id = ?', [gone.id]);
    const gid = await groupOf(a.id);
    await addMember(db.orm.em.fork(), gid, b.id);
    const inv = (who: string, userId: string) => send('post', `/v1/groups/${gid}/invites/users`, who, { userId });
    expect((await inv(outsider.id, b.id)).status).toBe(404);
    expect((await inv(a.id, a.id)).body.error).toBe('invalid_members');
    expect((await inv(a.id, crypto.randomUUID())).body.error).toBe('invalid_members');
    expect((await inv(a.id, gone.id)).body.error).toBe('invalid_members');
    expect((await inv(a.id, b.id)).body.error).toBe('already_member');
    expect((await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: 'x' })).status).toBe(400);
  });

  it('a re-invite within 24h of a rejection is 409 reinvite_too_soon; after 24h it works', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id, [b.id]);
    const [invite] = await incoming(b.id);
    await send('post', `/v1/invites/${invite!.id}/reject`, b.id);
    const again = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id });
    expect(again.status).toBe(409);
    expect(again.body.error).toBe('reinvite_too_soon');
    const real = clock;
    clock = new Date(real.getTime() + REINVITE_COOLDOWN_MS + 1000);
    try {
      expect((await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id })).status).toBe(201);
    } finally {
      clock = real;
    }
  });

  it('accepting at 50 members is 409 group_full and leaves the invite pending', async () => {
    const a = await user();
    const late = await user();
    const gid = await groupOf(a.id, [late.id]);
    const em = db.orm.em.fork();
    for (let i = 1; i < MAX_GROUP_MEMBERS; i++) await addMember(em, gid, (await createUser(em)).id);
    expect(await members(gid)).toHaveLength(MAX_GROUP_MEMBERS);
    const [invite] = await incoming(late.id);
    const res = await send('post', `/v1/invites/${invite!.id}/accept`, late.id);
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('group_full');
    expect(await incoming(late.id)).toHaveLength(1);
  });

  it('accepting brings back a member who left; accepting when already in is harmless', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id);
    await addMember(db.orm.em.fork(), gid, b.id);
    await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id);
    expect(await members(gid)).toEqual([a.id]);
    const invite = (await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id })).body as InviteDto;
    expect((await send('post', `/v1/invites/${invite.id}/accept`, b.id)).status).toBe(200);
    expect((await members(gid)).sort()).toEqual([a.id, b.id].sort());
    expect(await sql('select 1 from group_members where group_id = ? and user_id = ?', [gid, b.id])).toHaveLength(1);
    // A pending invite for someone who joined by code meanwhile is accepted without a second membership row.
    const c = await user();
    const pending = (await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: c.id })).body as InviteDto;
    await addMember(db.orm.em.fork(), gid, c.id);
    expect((await send('post', `/v1/invites/${pending.id}/accept`, c.id)).status).toBe(200);
    expect(await sql('select 1 from group_members where group_id = ? and user_id = ?', [gid, c.id])).toHaveLength(1);
  });

  it('an invite to a deleted group is hidden and cannot be accepted', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id, [b.id]);
    const [invite] = await incoming(b.id);
    expect((await send('delete', `/v1/groups/${gid}`, a.id)).status).toBe(204);
    expect(await incoming(b.id)).toEqual([]);
    expect((await send('post', `/v1/invites/${invite!.id}/accept`, b.id)).status).toBe(404);
  });

  it('a pending invitee may read the group photo; a stranger may not', async () => {
    const a = await user();
    const b = await user();
    const stranger = await user();
    const gid = await groupOf(a.id, [b.id]);
    const fileId = crypto.randomUUID();
    await sql(
      `insert into files (id, created_at, updated_at, owner_id, kind, storage_key, content_type, bytes, group_id)
       values (?, now(), now(), ?, 'group_photo', ?, 'image/png', 4, ?)`,
      [fileId, a.id, `files/${fileId}`, gid],
    );
    const can = async (id: string) => (await canReadFile(db.orm.em.fork(), id, fileId)) !== null;
    expect(await can(b.id)).toBe(true);
    expect(await can(stranger.id)).toBe(false);
    const [invite] = await incoming(b.id);
    await send('post', `/v1/invites/${invite!.id}/reject`, b.id);
    expect(await can(b.id)).toBe(false);
    // A pending invite to a deleted group does not open the photo either.
    const c = await user();
    await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: c.id });
    expect(await can(c.id)).toBe(true);
    await sql('update groups set deleted_at = now() where id = ?', [gid]);
    expect(await can(c.id)).toBe(false);
  });
});

describe('cancel', () => {
  it('the inviter or any current member cancels; others get 404', async () => {
    const a = await user();
    const m = await user();
    const b = await user();
    const outsider = await user();
    const gid = await groupOf(a.id);
    await addMember(db.orm.em.fork(), gid, m.id);
    const sentBy = async () => (await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id })).body as InviteDto;
    let invite = await sentBy();
    for (const who of [outsider.id, b.id]) expect((await send('delete', `/v1/invites/${invite.id}`, who)).status).toBe(404);
    expect((await send('delete', `/v1/invites/${invite.id}`, m.id)).status).toBe(204);
    expect(await incoming(b.id)).toEqual([]);
    expect((await send('post', `/v1/invites/${invite.id}/accept`, b.id)).status).toBe(404);
    expect((await send('delete', `/v1/invites/${invite.id}`, m.id)).status).toBe(404);
    invite = await sentBy();
    expect((await send('delete', `/v1/invites/${invite.id}`, a.id)).status).toBe(204);
    expect((await send('delete', `/v1/invites/${crypto.randomUUID()}`, a.id)).status).toBe(404);
  });
});

describe('connections', () => {
  it('a request accepted lets a non-group split succeed; before it, not_connected', async () => {
    const a = await user();
    const b = await user();
    const before = await send('post', '/v1/splits', a.id, split(a.id, b.id));
    expect(before.status).toBe(403);
    expect(before.body.error).toBe('not_connected');
    sent.length = 0;
    const req = await send('post', '/v1/connections', a.id, { userId: b.id });
    expect(req.status).toBe(201);
    expect(req.body).toMatchObject({ groupId: null, groupName: null, status: 'pending', inviter: { userId: a.id }, invitee: { userId: b.id } });
    expect(sent).toHaveLength(1);
    expect((await send('post', '/v1/splits', a.id, split(a.id, b.id))).status).toBe(403);
    // The same pending request comes back as is, from either side's retry.
    expect((await send('post', '/v1/connections', a.id, { userId: b.id })).body.id).toBe(req.body.id);
    expect((await incoming(b.id)).map((i) => i.id)).toEqual([req.body.id]);
    accepted.length = 0;
    expect((await send('post', `/v1/invites/${req.body.id}/accept`, b.id)).status).toBe(200);
    expect(accepted).toHaveLength(1);
    expect((await send('post', '/v1/splits', a.id, split(a.id, b.id))).status).toBe(201);
    expect((await send('post', '/v1/splits', b.id, split(b.id, a.id))).status).toBe(201);
    expect((await send('post', '/v1/settlements', b.id, { withUserId: a.id, paise: 100, direction: 'paid' })).status).toBe(201);
    expect(await sql('select 1 from connections where user_a_id in (?, ?) and user_b_id in (?, ?)', [a.id, b.id, a.id, b.id])).toHaveLength(1);
    // Already connected.
    const again = await send('post', '/v1/connections', b.id, { userId: a.id });
    expect(again.status).toBe(200);
    expect(again.body).toEqual({ connected: true });
  });

  it('people who share a group are already connected', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id);
    await addMember(db.orm.em.fork(), gid, b.id);
    expect((await send('post', '/v1/connections', a.id, { userId: b.id })).body).toEqual({ connected: true });
  });

  it('a request the other person sent first is accepted at once', async () => {
    const a = await user();
    const b = await user();
    await send('post', '/v1/connections', a.id, { userId: b.id });
    accepted.length = 0;
    const res = await send('post', '/v1/connections', b.id, { userId: a.id });
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ connected: true });
    expect(accepted).toHaveLength(1);
    expect(await outgoing(a.id)).toEqual([]);
    expect((await send('post', '/v1/splits', a.id, split(a.id, b.id))).status).toBe(201);
  });

  it('rejected: a re-request inside 24h is reinvite_too_soon, after 24h it works; a cancel clears it', async () => {
    const a = await user();
    const b = await user();
    const first = (await send('post', '/v1/connections', a.id, { userId: b.id })).body as InviteDto;
    await send('post', `/v1/invites/${first.id}/reject`, b.id);
    const soon = await send('post', '/v1/connections', a.id, { userId: b.id });
    expect(soon.status).toBe(409);
    expect(soon.body.error).toBe('reinvite_too_soon');
    // The rejected side may ask the other way round at once.
    const back = await send('post', '/v1/connections', b.id, { userId: a.id });
    expect(back.status).toBe(201);
    expect((await send('delete', `/v1/invites/${back.body.id}`, a.id)).status).toBe(404);
    expect((await send('delete', `/v1/invites/${back.body.id}`, b.id)).status).toBe(204);
    const real = clock;
    clock = new Date(real.getTime() + REINVITE_COOLDOWN_MS + 1000);
    try {
      expect((await send('post', '/v1/connections', a.id, { userId: b.id })).status).toBe(201);
    } finally {
      clock = real;
    }
  });

  it('self, unknown and deleted users are 400', async () => {
    const a = await user();
    const gone = await user();
    await sql('update users set deleted_at = now() where id = ?', [gone.id]);
    for (const userId of [a.id, crypto.randomUUID(), gone.id]) {
      expect((await send('post', '/v1/connections', a.id, { userId })).body.error).toBe('invalid_members');
    }
    expect((await send('post', '/v1/connections', a.id, {})).status).toBe(400);
  });
});

describe('service helpers', () => {
  it('insertPending returns the existing pending invite when the unique index trips', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id);
    const em = db.orm.em.fork();
    const first = await insertPending(em, gid, a.id, b.id);
    expect(await insertPending(em, gid, a.id, b.id)).toBe(first);
    const pair = await insertPending(em, null, a.id, b.id);
    expect(await insertPending(em, null, b.id, a.id)).toBe(pair);
  });

  it('insertPending passes other database errors on', async () => {
    const a = await user();
    await expect(insertPending(db.orm.em.fork(), null, a.id, crypto.randomUUID())).rejects.toMatchObject({ code: '23503' });
  });

  it('default hooks do nothing and the service works without hooks', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id);
    await noInviteEvents.onInvite({} as InviteDto);
    await noInviteEvents.onAccepted({} as InviteDto);
    const invite = await inviteToGroup(db.orm.em.fork(), a.id, gid, b.id, clock);
    expect((await acceptInvite(db.orm.em.fork(), b.id, invite.id, clock)).status).toBe('accepted');
    await expect(acceptInvite(db.orm.em.fork(), b.id, invite.id, clock)).rejects.toBeInstanceOf(HttpError);
  });
});

describe('account deletion', () => {
  it('removes the user invites and connections, and deletes a group whose only current member leaves', async () => {
    const del = await user();
    const pal = await user();
    const friend = await user();
    // connection + invites in both directions
    await send('post', '/v1/connections', del.id, { userId: pal.id }).then((r) => send('post', `/v1/invites/${r.body.id}/accept`, pal.id));
    const shared = await groupOf(pal.id, [del.id]);
    await send('post', '/v1/connections', friend.id, { userId: del.id });
    const own = await groupOf(del.id, [friend.id]);
    await cleanupDeletedAccount(db.orm.em.fork(), del.id);
    expect(await sql('select 1 from group_member_invites where inviter_id = ? or invitee_id = ?', [del.id, del.id])).toHaveLength(0);
    expect(await sql('select 1 from connections where user_a_id = ? or user_b_id = ?', [del.id, del.id])).toHaveLength(0);
    expect(await incoming(friend.id)).toEqual([]);
    // Others' invites to unrelated people stay.
    expect(await sql('select 1 from groups where id = ?', [shared])).toHaveLength(1);
    expect(await sql('select 1 from groups where id = ?', [own])).toHaveLength(0);
  });

  it('a group whose last CURRENT member deletes the account is removed, even when others left earlier', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id);
    await addMember(db.orm.em.fork(), gid, b.id);
    await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id);
    const code = (await send('post', `/v1/groups/${gid}/invites`, a.id)).body.code as string;
    await cleanupDeletedAccount(db.orm.em.fork(), a.id);
    expect(await sql('select 1 from groups where id = ?', [gid])).toHaveLength(0);
    const join = await send('post', '/v1/groups/join', b.id, { code });
    expect(join.status).toBe(404);
  });

  it('a group that still has a current member is kept', async () => {
    const a = await user();
    const b = await user();
    const gid = await groupOf(a.id);
    await addMember(db.orm.em.fork(), gid, b.id);
    await cleanupDeletedAccount(db.orm.em.fork(), a.id);
    expect(await sql('select 1 from groups where id = ?', [gid])).toHaveLength(1);
    expect(await members(gid)).toEqual([b.id]);
  });
});

describe('settling with a member who left', () => {
  it('an old debt with someone who left can be settled, then the group can be deleted', async () => {
    const a = await user();
    const l = await user();
    const gid = await groupOf(a.id);
    await addMember(db.orm.em.fork(), gid, l.id);
    // Nets cancel (l owes a 500, a owes l 500), so l may leave; deleting the second split revives a debt.
    const one = await send('post', '/v1/splits', a.id, { groupId: gid, ...split(a.id, l.id) });
    const two = await send('post', '/v1/splits', l.id, { groupId: gid, ...split(l.id, a.id) });
    expect(one.status).toBe(201);
    expect(two.status).toBe(201);
    expect((await send('delete', `/v1/groups/${gid}/members/${l.id}`, l.id)).status).toBe(204);
    expect((await send('delete', `/v1/splits/${two.body.id}`, a.id)).status).toBe(204);
    const blocked = await send('delete', `/v1/groups/${gid}`, a.id);
    expect(blocked.status).toBe(409);
    expect(blocked.body.error).toBe('balance_not_settled');
    const settle = await send('post', '/v1/settlements', l.id, { withUserId: a.id, groupId: gid, paise: 500, direction: 'paid' });
    // l left, so only a (a current member) may record it
    expect(settle.status).toBe(403);
    const ok = await send('post', '/v1/settlements', a.id, { withUserId: l.id, groupId: gid, paise: 500, direction: 'received' });
    expect(ok.status).toBe(201);
    expect((await send('delete', `/v1/groups/${gid}`, a.id)).status).toBe(204);
  });
});

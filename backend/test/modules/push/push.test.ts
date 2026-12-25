import type { PgBoss } from 'pg-boss';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { startJobs } from '../../../src/jobs/boss.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { FCM_BATCH, createFcmPush, createFirebasePush, type MulticastSender } from '../../../src/modules/push/fcm-push.js';
import { PUSH_QUEUE, registerPushJobs } from '../../../src/modules/push/jobs.js';
import {
  createInviteEvents,
  createSplitEvents,
  formatRupees,
  noSplitEvents,
  notifyUsers,
  runPushJob,
  type PushJob,
  upsertPushToken,
  type PushMessage,
  type PushPort,
} from '../../../src/modules/push/push.service.js';
import type { InviteDto } from '../../../src/modules/splits/member-invites.service.js';
import { connectedAmong } from '../../../src/modules/splits/splits.service.js';
import { GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createDevice, createUser } from '../../support/users.js';

let db: TestDb;
const entitlements: EntitlementPort = { ...noPremium, isPremium: async () => true };
const sent: { tokens: string[]; msg: PushMessage }[] = [];
let invalid: string[] = [];
let failSend = false;
const port: PushPort = {
  async send(tokens, msg) {
    if (failSend) throw new Error('fcm down');
    sent.push({ tokens, msg });
    return { invalidTokens: tokens.filter((t) => invalid.includes(t)) };
  },
};
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({
    orm: db.orm,
    config: db.config,
    deps: { splits: { entitlements }, pushQueue: async (job) => runPushJob(db.orm.em.fork(), port, job) },
  });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

const em = () => db.orm.em.fork();
const sql = (q: string, p: unknown[] = []) => em().execute(q, p as never[]) as unknown as Promise<Record<string, unknown>[]>;
const auth = async (id: string) => `Bearer ${await signAccessToken(db.config, id)}`;
const user = (overrides: Record<string, unknown> = {}) => createUser(em(), overrides);
const send = async (method: 'get' | 'post' | 'put' | 'patch' | 'delete', path: string, id: string, body?: unknown) => {
  const r = request(app)[method](path).set('Authorization', await auth(id));
  return body === undefined ? r : r.send(body as object);
};
let seq = 0;
/** Registers a token for the user through the API and returns it. */
async function tokenFor(id: string): Promise<string> {
  const token = `tok-${id}-${++seq}`;
  await createDevice(em(), id, { deviceId: `dev-${seq}` });
  expect((await send('put', '/v1/me/push-token', id, { deviceId: `dev-${seq}`, token, platform: 'android' })).status).toBe(204);
  return token;
}
async function group(name: string, ...users: { id: string }[]) {
  const e = em();
  const g = e.create(GroupSchema, { name, createdBy: users[0]!.id } as never);
  for (const u of users) e.create(GroupMemberSchema, { group: g.id, user: u.id } as never);
  await e.flush();
  return g.id;
}
const connect = async (a: { id: string }, b: { id: string }) => {
  const [x, y] = [a.id, b.id].sort();
  await sql('insert into connections (id, created_at, updated_at, user_a_id, user_b_id) values (?, now(), now(), ?, ?)', [crypto.randomUUID(), x, y]);
};
const split = (payer: string, other: string, extra: Record<string, unknown> = {}) => ({
  paise: 12500000,
  payerUserId: payer,
  shares: [
    { userId: payer, paise: 6250000 },
    { userId: other, paise: 6250000 },
  ],
  ...extra,
});
const lastTo = (token: string) => sent.filter((s) => s.tokens.includes(token)).at(-1);

describe('tokens', () => {
  it('token upsert and move between users', async () => {
    const [a, b] = [await user(), await user()];
    await createDevice(em(), a.id, { deviceId: 'd1' });
    await createDevice(em(), b.id, { deviceId: 'other-dev' });
    const put = (id: string, token: string, deviceId = 'd1', platform = 'ios') => send('put', '/v1/me/push-token', id, { deviceId, token, platform });
    expect((await put(a.id, 'T1')).status).toBe(204);
    expect((await put(a.id, 'T2')).status).toBe(204);
    expect(await sql('select token, platform from push_tokens where user_id = ?', [a.id])).toEqual([{ token: 'T2', platform: 'ios' }]);
    // The same device token now belongs to another account: it moves.
    expect((await put(b.id, 'T2', 'other-dev', 'android')).status).toBe(204);
    expect(await sql('select 1 from push_tokens where user_id = ?', [a.id])).toHaveLength(0);
    expect(await sql('select device_id, platform from push_tokens where user_id = ?', [b.id])).toEqual([{ device_id: 'other-dev', platform: 'android' }]);
    expect((await put(b.id, 'T2', 'other-dev', 'android')).status).toBe(204);
    expect(await sql('select 1 from push_tokens where token = ?', ['T2'])).toHaveLength(1);
  });

  it('rejects bad bodies and anonymous calls; the token is never returned', async () => {
    const a = await user();
    await createDevice(em(), a.id, { deviceId: 'd' });
    expect((await send('put', '/v1/me/push-token', a.id, { deviceId: 'd', token: 't', platform: 'web' })).status).toBe(400);
    expect((await send('put', '/v1/me/push-token', a.id, { deviceId: 'd', token: 't', platform: 'ios', extra: 1 })).status).toBe(400);
    expect((await send('delete', '/v1/me/push-token', a.id, {})).status).toBe(400);
    expect((await request(app).put('/v1/me/push-token').send({ deviceId: 'd', token: 't', platform: 'ios' })).status).toBe(401);
    const res = await send('put', '/v1/me/push-token', a.id, { deviceId: 'd', token: 'SECRET-TOKEN', platform: 'ios' });
    expect(JSON.stringify(res.body) + res.text).not.toContain('SECRET-TOKEN');
  });

  it('DELETE push-token removes it', async () => {
    const a = await user();
    await tokenFor(a.id);
    const dev = (await sql('select device_id from push_tokens where user_id = ?', [a.id]))[0]!.device_id;
    expect((await send('delete', '/v1/me/push-token', a.id, { deviceId: dev })).status).toBe(204);
    expect(await sql('select 1 from push_tokens where user_id = ?', [a.id])).toHaveLength(0);
    expect((await send('delete', '/v1/me/push-token', a.id, { deviceId: dev })).status).toBe(204);
  });

  it('account deletion wipes tokens', async () => {
    const [a, b] = [await user(), await user()];
    await tokenFor(a.id);
    await tokenFor(b.id);
    await em().transactional((tx) => cleanupDeletedAccount(tx, a.id));
    expect(await sql('select 1 from push_tokens where user_id = ?', [a.id])).toHaveLength(0);
    expect(await sql('select 1 from push_tokens where user_id = ?', [b.id])).toHaveLength(1);
  });
});

describe('token race', () => {
  it('a unique violation from a concurrent move is retried once; other errors are not', async () => {
    const a = await user();
    await createDevice(em(), a.id, { deviceId: 'race-dev' });
    const e = em();
    const real = e.transactional.bind(e);
    let calls = 0;
    vi.spyOn(e, 'transactional').mockImplementation((async (fn: never) => {
      if (++calls === 1) throw Object.assign(new Error('dup'), { code: '23505' });
      return real(fn);
    }) as never);
    await upsertPushToken(e, a.id, 'race-dev', 'RACE-TOKEN', 'ios');
    expect(calls).toBe(2);
    expect(await sql('select 1 from push_tokens where token = ?', ['RACE-TOKEN'])).toHaveLength(1);
    const e2 = em();
    vi.spyOn(e2, 'transactional').mockRejectedValue(Object.assign(new Error('other'), { code: '40001' }));
    await expect(upsertPushToken(e2, a.id, 'race-dev', 'X', 'ios')).rejects.toThrow('other');
  });
});

describe('invites', () => {
  it('invite sends to invitee with kind invite and inviteId', async () => {
    const [a, b] = [await user({ name: 'Asha' }), await user()];
    const gid = await group('Goa', a);
    const tok = await tokenFor(b.id);
    const res = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id });
    expect(res.status).toBe(201);
    expect(lastTo(tok)!.msg).toEqual({
      title: 'Fincy',
      body: 'Asha invited you to Goa',
      data: { kind: 'invite', inviteId: res.body.id, groupId: gid },
    });
  });

  it('a group created with members invites them with a push', async () => {
    const [a, b] = [await user({ name: 'Maya' }), await user()];
    const tok = await tokenFor(b.id);
    const res = await send('post', '/v1/groups', a.id, { name: 'Flat', memberUserIds: [b.id] });
    expect(res.status).toBe(201);
    expect(lastTo(tok)!.msg.body).toBe('Maya invited you to Flat');
  });

  it('one-to-one request and accept notify, and accept notifies the inviter', async () => {
    const [a, b] = [await user({ name: 'Ravi' }), await user({ name: 'Sita' })];
    const [ta, tb] = [await tokenFor(a.id), await tokenFor(b.id)];
    const req = await send('post', '/v1/connections', a.id, { userId: b.id });
    expect(lastTo(tb)!.msg).toMatchObject({ body: 'Ravi wants to split with you', data: { kind: 'invite', inviteId: req.body.id } });
    expect((await send('post', `/v1/invites/${req.body.id}/accept`, b.id)).status).toBe(200);
    expect(lastTo(ta)!.msg).toMatchObject({ body: 'Sita accepted your split request', data: { kind: 'invite_accepted', inviteId: req.body.id } });
  });

  it('accept notifies the inviter about a group', async () => {
    const [a, b] = [await user(), await user({ name: 'Dev' })];
    const gid = await group('Trip', a);
    const ta = await tokenFor(a.id);
    const inv = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id });
    await send('post', `/v1/invites/${inv.body.id}/accept`, b.id);
    expect(lastTo(ta)!.msg).toMatchObject({ body: 'Dev joined Trip', data: { kind: 'invite_accepted', groupId: gid } });
  });

  it('a throwing push port never fails the request', async () => {
    const [a, b] = [await user(), await user()];
    await tokenFor(b.id);
    const gid = await group('Boom', a);
    const errs = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    failSend = true;
    try {
      const res = await send('post', `/v1/groups/${gid}/invites/users`, a.id, { userId: b.id });
      expect(res.status).toBe(201);
      expect(errs).toHaveBeenCalledWith('push_enqueue_failed');
      const made = await send('post', '/v1/groups', a.id, { name: 'Also', memberUserIds: [b.id] });
      expect(made.status).toBe(201);
    } finally {
      failSend = false;
      errs.mockRestore();
    }
  });

  it('hooks swallow their own failures and use a fallback name', async () => {
    const errs = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    try {
      const events = createInviteEvents(() => {
        throw new Error('no db');
      }, async () => undefined);
      const person = { userId: crypto.randomUUID(), name: '', orbHue: 'azure' };
      const dto: InviteDto = { id: 'i', groupId: null, groupName: null, groupPhotoFileId: null, inviter: person, invitee: person, status: 'pending', createdAt: '' };
      await expect(events.onInvite(dto)).resolves.toBeUndefined();
      await expect(events.onAccepted(dto)).resolves.toBeUndefined();
      expect(errs).toHaveBeenCalledTimes(2);
      const jobs: PushMessage[] = [];
      const [x, y] = [await user({ name: '' }), await user({ name: '' })];
      const ok = createInviteEvents(em, async (j) => void jobs.push(j.msg));
      await ok.onInvite({ ...dto, inviter: { ...person, userId: x.id }, invitee: { ...person, userId: y.id } });
      expect(jobs[0]!.body).toBe('Someone wants to split with you');
      await ok.onAccepted({ ...dto, inviter: { ...person, userId: x.id }, invitee: { ...person, userId: y.id } });
      expect(jobs[1]!.body).toBe('Someone accepted your split request');
    } finally {
      errs.mockRestore();
    }
  });
});

describe('splits', () => {
  it('split create notifies other participants not actor', async () => {
    const [a, b, c] = [await user({ name: 'Asha' }), await user(), await user()];
    const [ta, tb, tc] = [await tokenFor(a.id), await tokenFor(b.id), await tokenFor(c.id)];
    const gid = await group('Goa', a, b, c);
    const before = sent.length;
    const res = await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: gid }));
    expect(res.status).toBe(201);
    expect(sent.length).toBe(before + 1);
    // The actor is left out; every current member (even a non-participant) gets it.
    expect(sent.at(-1)!.tokens.sort()).toEqual([tb, tc].sort());
    expect(sent.at(-1)!.tokens).not.toContain(ta);
    expect(sent.at(-1)!.msg).toEqual({ title: 'Fincy', body: 'Asha added a ₹1,25,000 split in Goa', data: { kind: 'split_added', splitId: res.body.id, groupId: gid } });
  });

  it('a one-to-one split goes to the other participant', async () => {
    const [a, b, c] = [await user({ name: 'Asha' }), await user(), await user()];
    await connect(a, b);
    const [tb, tc] = [await tokenFor(b.id), await tokenFor(c.id)];
    const res = await send('post', '/v1/splits', a.id, split(a.id, b.id, { paise: 125050, shares: [{ userId: a.id, paise: 25 }, { userId: b.id, paise: 125025 }] }));
    expect(res.status).toBe(201);
    expect(lastTo(tb)!.msg).toEqual({ title: 'Fincy', body: 'Asha added a ₹1,250.50 split with you', data: { kind: 'split_added', splitId: res.body.id } });
    expect(lastTo(tc)).toBeUndefined();
  });

  it('edit and delete notify, in and outside a group', async () => {
    const [a, b] = [await user({ name: 'Asha' }), await user({ name: 'Bo' })];
    const gid = await group('Goa', a, b);
    const tb = await tokenFor(b.id);
    const ta = await tokenFor(a.id);
    const made = await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: gid }));
    expect((await send('patch', `/v1/splits/${made.body.id}`, a.id, { note: 'hi' })).status).toBe(200);
    expect(lastTo(tb)!.msg).toMatchObject({ body: 'Asha edited a split in Goa', data: { kind: 'split_edited', groupId: gid } });
    expect((await send('delete', `/v1/splits/${made.body.id}`, b.id)).status).toBe(204);
    expect(lastTo(ta)!.msg).toMatchObject({ body: 'Bo deleted a split in Goa', data: { kind: 'split_deleted' } });

    await connect(a, b);
    const solo = await send('post', '/v1/splits', a.id, split(a.id, b.id));
    await send('patch', `/v1/splits/${solo.body.id}`, a.id, { note: 'x' });
    expect(lastTo(tb)!.msg.body).toBe('Asha edited a split with you');
  });

  it('an edit that changes nothing sends no push and records no editor', async () => {
    const [a, b] = [await user({ name: 'Asha' }), await user({ name: 'Bo' })];
    const gid = await group('Goa', a, b);
    const made = await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: gid }));
    const before = sent.length;
    const res = await send('patch', `/v1/splits/${made.body.id}`, a.id, {});
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ id: made.body.id, updatedBy: null });
    expect(sent.length).toBe(before);
  });

  it('a group split event goes to current members only, not to a participant who left', async () => {
    const [a, b, c] = [await user({ name: 'Asha' }), await user(), await user()];
    const [ta, tb, tc] = [await tokenFor(a.id), await tokenFor(b.id), await tokenFor(c.id)];
    const gid = await group('Goa', a, b, c);
    // B paid for and owes only their own share: net zero, so B may leave.
    const made = await send('post', '/v1/splits', a.id, { paise: 10000, payerUserId: b.id, shares: [{ userId: b.id, paise: 10000 }], groupId: gid });
    expect(made.status).toBe(201);
    expect((await send('delete', `/v1/groups/${gid}/members/${b.id}`, b.id)).status).toBe(204);
    const before = sent.length;
    expect((await send('patch', `/v1/splits/${made.body.id}`, a.id, { note: 'n' })).status).toBe(200);
    expect(sent.length).toBe(before + 1);
    expect(sent.at(-1)!.tokens).toEqual([tc]);
    expect(sent.at(-1)!.tokens).not.toContain(ta);
    expect(lastTo(tb)!.msg.body).not.toContain('edited');
  });

  it('split_push false skips user', async () => {
    const [a, b, c] = [await user(), await user({ splitPush: false }), await user()];
    const [tb, tc] = [await tokenFor(b.id), await tokenFor(c.id)];
    const gid = await group('Mute', a, b, c);
    await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: gid }));
    expect(lastTo(tb)).toBeUndefined();
    expect(lastTo(tc)).toBeDefined();
    // Only muted recipients: nothing is enqueued at all.
    const before = sent.length;
    await send('patch', '/v1/me', c.id, { splitPush: false });
    await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: gid }));
    expect(sent.length).toBe(before);
    expect((await send('get', '/v1/me', c.id)).body.splitPush).toBe(false);
  });

  it('invalid tokens deleted', async () => {
    const [a, b] = [await user(), await user()];
    const [t1, t2] = [await tokenFor(b.id), await tokenFor(b.id)];
    invalid = [t1];
    try {
      await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: await group('Dead', a, b) }));
    } finally {
      invalid = [];
    }
    expect((await sql('select token from push_tokens where user_id = ?', [b.id])).map((r) => r.token)).toEqual([t2]);
  });

  it('a user with no tokens is skipped quietly', async () => {
    const [a, b] = [await user(), await user()];
    const before = sent.length;
    await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: await group('NoTok', a, b) }));
    expect(sent.length).toBe(before);
  });

  it('settlement notifies with amount formatted ₹1,250.50', async () => {
    const [a, b] = [await user({ name: 'Asha' }), await user()];
    await connect(a, b);
    const tb = await tokenFor(b.id);
    const res = await send('post', '/v1/settlements', a.id, { withUserId: b.id, paise: 125050, direction: 'paid' });
    expect(res.status).toBe(201);
    expect(lastTo(tb)!.msg).toEqual({ title: 'Fincy', body: 'Asha recorded a ₹1,250.50 settle-up with you', data: { kind: 'settlement' } });
  });

  it('a group settlement push carries the group id', async () => {
    const [a, b] = [await user({ name: 'Asha' }), await user()];
    const gid = await group('Goa', a, b);
    const tb = await tokenFor(b.id);
    await send('post', '/v1/settlements', a.id, { withUserId: b.id, groupId: gid, paise: 5000, direction: 'paid' });
    expect(lastTo(tb)!.msg.data).toEqual({ kind: 'settlement', groupId: gid });
  });

  it('a one to one edit also tells a person the edit took off the split', async () => {
    const [a, b, c] = [await user({ name: 'Asha' }), await user(), await user()];
    await connect(a, b);
    await connect(a, c);
    const [tb, tc] = [await tokenFor(b.id), await tokenFor(c.id)];
    const made = await send('post', '/v1/splits', a.id, split(a.id, b.id));
    const before = sent.length;
    const res = await send('patch', `/v1/splits/${made.body.id}`, a.id, {
      paise: 10000,
      shares: [
        { userId: a.id, paise: 5000 },
        { userId: c.id, paise: 5000 },
      ],
    });
    expect(res.status).toBe(200);
    expect(sent.slice(before).flatMap((s) => s.tokens).sort()).toEqual([tb, tc].sort());
  });

  it('events never throw and a failed lookup is only logged', async () => {
    const errs = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    try {
      const events = createSplitEvents(async () => undefined);
      await expect(events.split(em(), 'added', crypto.randomUUID(), crypto.randomUUID())).resolves.toBeUndefined();
      await expect(events.settlement(em(), crypto.randomUUID(), crypto.randomUUID(), 100)).resolves.toBeUndefined();
      expect(errs).toHaveBeenCalledTimes(2);
      expect(await noSplitEvents.split(em(), 'added', 'x', 'y')).toBeUndefined();
      expect(await noSplitEvents.settlement(em(), 'x', 'y', 1)).toBeUndefined();
      // An actor with no name reads as "Someone".
      const [a, b] = [await user({ name: '' }), await user()];
      const jobs: PushMessage[] = [];
      await createSplitEvents(async (j) => void jobs.push(j.msg)).settlement(em(), a.id, b.id, 5);
      expect(jobs[0]!.body).toBe('Someone recorded a ₹0.05 settle-up with you');
      // Balances that cancelled out moved no money, so no "₹0".
      await createSplitEvents(async (j) => void jobs.push(j.msg)).settlementDeleted(em(), a.id, b.id, crypto.randomUUID(), 0);
      expect(jobs[1]!.body).toBe('Someone removed a settle-up with you');
    } finally {
      errs.mockRestore();
    }
  });

  it('a failing enqueue and a push failure never fail a split request', async () => {
    const errs = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const a = await user();
    const b = await user();
    await tokenFor(b.id);
    failSend = true;
    try {
      const res = await send('post', '/v1/splits', a.id, split(a.id, b.id, { groupId: await group('Down', a, b) }));
      expect(res.status).toBe(201);
      expect(errs).toHaveBeenCalledWith('push_enqueue_failed');
    } finally {
      failSend = false;
      errs.mockRestore();
    }
  });
});

describe('notifyUsers', () => {
  it('drops the actor, duplicates and deleted accounts; nothing left means no job', async () => {
    const [a, b, gone] = [await user(), await user(), await user({ deletedAt: new Date() })];
    const jobs: string[][] = [];
    const msg: PushMessage = { title: 't', body: 'b', data: {} };
    await notifyUsers(em(), async (j) => void jobs.push(j.userIds), [a.id, a.id, b.id, gone.id], msg, a.id);
    expect(jobs).toEqual([[b.id]]);
    await notifyUsers(em(), async (j) => void jobs.push(j.userIds), [a.id], msg, a.id);
    await notifyUsers(em(), async (j) => void jobs.push(j.userIds), [gone.id], msg);
    expect(jobs).toHaveLength(1);
  });
});

describe('formatRupees', () => {
  it.each([
    [0, '₹0'],
    [5, '₹0.05'],
    [100, '₹1'],
    [99900, '₹999'],
    [100000, '₹1,000'],
    [125000, '₹1,250'],
    [125050, '₹1,250.50'],
    [1234500, '₹12,345'],
    [12500000, '₹1,25,000'],
    [1000000000, '₹1,00,00,000'],
  ])('%i paise is %s', (paise, text) => expect(formatRupees(paise)).toBe(text));
});

describe('fcm adapter', () => {
  const msg: PushMessage = { title: 'T', body: 'B', data: { kind: 'x' } };
  it('fcm adapter maps not-registered errors to invalidTokens', async () => {
    const calls: unknown[] = [];
    const messaging: MulticastSender = {
      async sendEachForMulticast(m) {
        calls.push(m);
        const fail = (code: string) => ({ success: false, error: { code, message: 'm' } });
        return {
          successCount: 1,
          failureCount: 4,
          responses: [
            { success: true, messageId: 'm' },
            fail('messaging/registration-token-not-registered'),
            fail('messaging/invalid-registration-token'),
            fail('messaging/internal-error'),
            { success: false },
          ],
        } as never;
      },
    };
    const res = await createFcmPush(messaging).send(['a', 'b', 'c', 'd', 'e'], msg);
    expect(res.invalidTokens).toEqual(['b', 'c']);
    expect(calls[0]).toEqual({
      tokens: ['a', 'b', 'c', 'd', 'e'],
      notification: { title: 'T', body: 'B' },
      data: { kind: 'x' },
      android: { priority: 'high', notification: { channelId: 'splits' } },
    });
  });

  it('sends in batches of 500 and lets a whole-call failure throw', async () => {
    const sizes: number[] = [];
    const ok: MulticastSender = {
      async sendEachForMulticast(m) {
        sizes.push(m.tokens.length);
        return { successCount: m.tokens.length, failureCount: 0, responses: m.tokens.map(() => ({ success: true })) } as never;
      },
    };
    const tokens = Array.from({ length: FCM_BATCH + 3 }, (_, i) => `t${i}`);
    expect(await createFcmPush(ok).send(tokens, msg)).toEqual({ invalidTokens: [] });
    expect(sizes).toEqual([FCM_BATCH, 3]);
    const down: MulticastSender = { sendEachForMulticast: async () => Promise.reject(new Error('fcm down')) };
    await expect(createFcmPush(down).send(['a'], msg)).rejects.toThrow('fcm down');
  });

  it('the real port does nothing without a Firebase project and builds with one', async () => {
    expect(await createFirebasePush({ FIREBASE_PROJECT_ID: undefined, FIREBASE_SERVICE_ACCOUNT_JSON: undefined }).send(['a'], msg)).toEqual({ invalidTokens: [] });
    const key = JSON.stringify({ project_id: 'demo-fincy', client_email: 'x@demo-fincy.iam.gserviceaccount.com', private_key: (await import('node:crypto')).generateKeyPairSync('rsa', { modulusLength: 2048, privateKeyEncoding: { type: 'pkcs8', format: 'pem' }, publicKeyEncoding: { type: 'spki', format: 'pem' } }).privateKey });
    expect(createFirebasePush({ FIREBASE_PROJECT_ID: 'demo-fincy', FIREBASE_SERVICE_ACCOUNT_JSON: key }).send).toBeTypeOf('function');
    // Second build reuses the named app.
    expect(createFirebasePush({ FIREBASE_PROJECT_ID: 'demo-fincy', FIREBASE_SERVICE_ACCOUNT_JSON: undefined }).send).toBeTypeOf('function');
  });
});

describe('push.send job', () => {
  it('runs through pg-boss: the enqueuer sends, the worker delivers and prunes', async () => {
    const [a, b] = [await user(), await user()];
    const tb = await tokenFor(b.id);
    const boss: PgBoss = await startJobs(db.config);
    try {
      const enqueue = await registerPushJobs(boss, db.orm, port);
      const before = sent.length;
      await enqueue({ userIds: [b.id, a.id], msg: { title: 'T', body: 'queued', data: {} } });
      await vi.waitFor(() => expect(sent.length).toBe(before + 1), { timeout: 15_000 });
      expect(sent.at(-1)).toEqual({ tokens: [tb], msg: { title: 'T', body: 'queued', data: {} } });
      expect(PUSH_QUEUE).toBe('push.send');
      // The text has names and amounts: a sent job does not stay in the job table.
      await vi.waitFor(async () => expect(await sql('select 1 from pgboss.job where name = ?', [PUSH_QUEUE])).toEqual([]));
    } finally {
      await boss.stop({ graceful: false });
    }
  });
});

describe('push.send job that fails', () => {
  it('is retried, then given up on and deleted, so its text is not kept', async () => {
    let work!: (jobs: unknown[]) => Promise<void>;
    const boss = {
      createQueue: vi.fn(),
      work: vi.fn(async (_queue: string, _options: unknown, handler: typeof work) => void (work = handler)),
      send: vi.fn(),
      deleteJob: vi.fn(),
    };
    const enqueue = await registerPushJobs(boss as unknown as PgBoss, db.orm, port);
    const b = await user();
    await tokenFor(b.id);
    const data: PushJob = { userIds: [b.id], msg: { title: 'T', body: 'Rohan added a split', data: {} } };
    await enqueue(data);
    expect(boss.send).toHaveBeenCalledWith(PUSH_QUEUE, data, expect.objectContaining({ retryLimit: 3, retentionSeconds: 3600, deleteAfterSeconds: 1 }));
    const error = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    failSend = true;
    try {
      await expect(work([{ id: 'j1', data, retryCount: 2, retryLimit: 3 }])).rejects.toThrow('fcm down');
      expect(boss.deleteJob).not.toHaveBeenCalled();
      await work([{ id: 'j1', data, retryCount: 3, retryLimit: 3 }]);
      expect(boss.deleteJob).toHaveBeenCalledWith(PUSH_QUEUE, 'j1');
      expect(error).toHaveBeenCalledWith('push_send_failed');
    } finally {
      failSend = false;
      error.mockRestore();
    }
  });
});

describe('POST /groups rate limit and connectedAmong', () => {
  it('the 31st group creation in a minute is 429 (shared invite_send limiter)', async () => {
    const a = await user();
    for (let i = 0; i < 30; i++) expect((await send('post', '/v1/groups', a.id, { name: `G${i}`, memberUserIds: [] })).status).toBe(201);
    expect((await send('post', '/v1/groups', a.id, { name: 'G31', memberUserIds: [] })).status).toBe(429);
  });

  it('connectedAmong with nobody to check is empty and runs no query', async () => {
    const execute = vi.fn();
    expect((await connectedAmong({ execute } as never, crypto.randomUUID(), [])).size).toBe(0);
    expect(execute).not.toHaveBeenCalled();
  });
});

import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { deleteAccount } from '../../../src/modules/auth/auth.service.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { createSplitEvents, noSplitEvents, type PushJob } from '../../../src/modules/push/push.service.js';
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

const user = (overrides: Record<string, unknown> = {}) => createUser(db.orm.em.fork(), overrides);
const send = async (method: 'get' | 'post' | 'delete', path: string, id: string, body?: unknown) => {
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
const pair = async () => {
  const [a, b] = [await user({ name: 'Asha' }), await user({ name: 'Ben' })];
  await connect(a, b);
  return [a, b] as const;
};
const settle = async (from: { id: string }, to: { id: string }, extra: Record<string, unknown> = {}) => {
  const res = await send('post', '/v1/settlements', from.id, { withUserId: to.id, paise: 1000, direction: 'paid', ...extra });
  expect(res.status).toBe(201);
  return res.body as Record<string, unknown> & { id: string };
};
const net = async (viewer: { id: string }, other: { id: string }) =>
  ((await send('get', '/v1/balances', viewer.id)).body as { userId: string; netPaise: number }[]).find((b) => b.userId === other.id)?.netPaise ?? 0;

describe('POST /v1/settlements (date and note)', () => {
  it('returns the SettlementDto with defaults: today IST, no note, not deleted', async () => {
    const [a, b] = await pair();
    const dto = await settle(a, b);
    expect(dto).toEqual({
      id: dto.id,
      groupId: null,
      fromUserId: a.id,
      toUserId: b.id,
      withUserId: b.id,
      direction: 'paid',
      paise: 1000,
      occurredOn: '2026-12-12',
      note: null,
      createdBy: a.id,
      createdAt: expect.stringMatching(/Z$/),
      deleted: false,
      settleUpId: null,
    });
  });

  it('stores the date and the trimmed note', async () => {
    const [a, b] = await pair();
    const dto = await settle(a, b, { occurredOn: '2026-12-01', note: '  UPI to Ben  ', direction: 'received' });
    expect(dto).toMatchObject({ occurredOn: '2026-12-01', note: 'UPI to Ben', direction: 'received' });
    expect((await sql('select to_char(occurred_on, \'YYYY-MM-DD\') as d, note from settlements where id = ?', [dto.id]))[0]).toEqual({
      d: '2026-12-01',
      note: 'UPI to Ben',
    });
  });

  it('accepts IST tomorrow and 2000-01-01; refuses later, earlier, malformed and unreal days and a long note', async () => {
    const [a, b] = await pair();
    expect((await settle(a, b, { occurredOn: '2026-12-13' })).occurredOn).toBe('2026-12-13');
    expect((await settle(a, b, { occurredOn: '2000-01-01' })).occurredOn).toBe('2000-01-01');
    const bad = [{ occurredOn: '2026-12-14' }, { occurredOn: '1999-12-31' }, { occurredOn: 'tomorrow' }, { occurredOn: '2026-02-30' }, { note: 'x'.repeat(201) }];
    for (const extra of bad) {
      expect((await send('post', '/v1/settlements', a.id, { withUserId: b.id, paise: 1, direction: 'paid', ...extra })).status).toBe(400);
    }
    expect((await settle(a, b, { note: 'x'.repeat(200) })).note).toHaveLength(200);
  });

  it('stores an empty or blank note as null', async () => {
    const [a, b] = await pair();
    expect((await settle(a, b, { note: '' })).note).toBeNull();
    const blank = await settle(a, b, { note: '   ' });
    expect(blank.note).toBeNull();
    expect((await sql('select note from settlements where id = ?', [blank.id]))[0]).toEqual({ note: null });
  });

  it('the recorder sees their direction, the other person sees it flipped', async () => {
    const [a, b] = await pair();
    const dto = await settle(a, b);
    const mine = (await send('get', `/v1/settlements?withUserId=${b.id}`, a.id)).body.items[0];
    const theirs = (await send('get', `/v1/settlements?withUserId=${a.id}`, b.id)).body.items[0];
    expect(mine).toMatchObject({ id: dto.id, withUserId: b.id, direction: 'paid', createdBy: a.id });
    expect(theirs).toMatchObject({ id: dto.id, withUserId: a.id, direction: 'received', createdBy: a.id });
    const recvd = await settle(b, a, { direction: 'received' });
    expect((await send('get', `/v1/settlements?withUserId=${b.id}`, a.id)).body.items.find((i: { id: string }) => i.id === recvd.id)).toMatchObject({
      direction: 'paid',
      withUserId: b.id,
    });
  });
});

describe('POST /v1/settlements with a deleted account (#40)', () => {
  const remove = (u: { id: string }) => deleteAccount(db.orm.em.fork(), u.id, cleanupDeletedAccount);
  const post = (from: { id: string }, to: { id: string }, body: Record<string, unknown>) =>
    send('post', '/v1/settlements', from.id, { withUserId: to.id, ...body });
  /** `payer` paid 2000, split in half with `other`. */
  const owe = async (payer: { id: string }, other: { id: string }, groupId?: string) => {
    const res = await send('post', '/v1/splits', payer.id, {
      groupId,
      paise: 2000,
      payerUserId: payer.id,
      shares: [
        { userId: payer.id, paise: 1000 },
        { userId: other.id, paise: 1000 },
      ],
    });
    expect(res.status).toBe(201);
  };

  it('closes an open group balance, so the group can be left and deleted; nobody is told', async () => {
    const [a, b, gone] = [await user(), await user(), await user()];
    const g = await group('Flat', a, b, gone);
    await owe(a, gone, g);
    await owe(gone, b, g);
    await remove(gone);
    expect((await send('delete', `/v1/groups/${g}`, a.id)).status).toBe(409);
    jobs.length = 0;

    const received = await post(a, gone, { groupId: g, paise: 1000, direction: 'received' });
    expect(received.status).toBe(201);
    expect((await post(b, gone, { groupId: g, paise: 1000, direction: 'paid' })).status).toBe(201);
    expect(jobs).toEqual([]);
    expect(await net(a, gone)).toBe(0);
    expect((await send('delete', `/v1/groups/${g}/members/${b.id}`, b.id)).status).toBe(204);
    expect((await send('delete', `/v1/groups/${g}`, a.id)).status).toBe(204);
  });

  it('clears the notes of the settle-ups they recorded, not those of others', async () => {
    const [a, gone] = await pair();
    const mine = await post(gone, a, { paise: 100, direction: 'paid', note: 'my own words' });
    const theirs = await post(a, gone, { paise: 100, direction: 'paid', note: 'kept' });
    expect([mine.status, theirs.status]).toEqual([201, 201]);
    await remove(gone);
    expect(await sql('select note from settlements where id = ?', [mine.body.id])).toEqual([{ note: null }]);
    expect(await sql('select note from settlements where id = ?', [theirs.body.id])).toEqual([{ note: 'kept' }]);
  });

  it('closes a one to one balance, in parts', async () => {
    const [a, gone] = await pair();
    await owe(a, gone);
    await remove(gone);
    expect((await post(a, gone, { paise: 400, direction: 'received' })).status).toBe(201);
    expect((await post(a, gone, { paise: 600, direction: 'received' })).status).toBe(201);
    expect(await net(a, gone)).toBe(0);
  });

  it('refuses anything that does not pay down what is open', async () => {
    const [a, stranger] = [await user(), await user()];
    const [, gone] = [a, await user()];
    const g = await group('Flat', a, gone);
    await owe(a, gone, g);
    await remove(gone);
    const refused = async (from: { id: string }, body: Record<string, unknown>) => (await post(from, gone, body)).status;
    // Wrong direction, more than is owed, no balance in that scope, and a caller with no balance.
    expect(await refused(a, { groupId: g, paise: 1000, direction: 'paid' })).toBe(403);
    expect(await refused(a, { groupId: g, paise: 1001, direction: 'received' })).toBe(403);
    expect(await refused(stranger, { groupId: g, paise: 1000, direction: 'received' })).toBe(403);
    expect(await refused(stranger, { paise: 1000, direction: 'received' })).toBe(400);
    expect((await post(a, gone, { groupId: g, paise: 1000, direction: 'received' })).status).toBe(201);
    expect(await refused(a, { groupId: g, paise: 1, direction: 'received' })).toBe(403);
    expect(await refused(a, { paise: 1, direction: 'received' })).toBe(400);
  });
});

describe('GET /v1/settlements', () => {
  it('needs groupId or withUserId, valid ids and a sane limit', async () => {
    const a = await user();
    expect((await send('get', '/v1/settlements', a.id)).status).toBe(400);
    expect((await send('get', '/v1/settlements?groupId=nope', a.id)).status).toBe(400);
    expect((await send('get', `/v1/settlements?withUserId=${a.id}&limit=51`, a.id)).status).toBe(400);
    expect((await send('get', `/v1/settlements?withUserId=${a.id}&before=junk`, a.id)).status).toBe(400);
    expect((await request(app).get(`/v1/settlements?withUserId=${a.id}`)).status).toBe(401);
  });

  it('lists every settlement of a group for a current member; a third member has no direction', async () => {
    const [a, b, c] = [await user(), await user(), await user()];
    const g = await group('Goa', a, b, c);
    const ab = await settle(a, b, { groupId: g, occurredOn: '2026-12-02' });
    const bc = await settle(c, b, { groupId: g, occurredOn: '2026-12-03', direction: 'received' }); // b paid c
    await settle(a, b); // not in the group
    const asA = await send('get', `/v1/settlements?groupId=${g}`, a.id);
    expect(asA.status).toBe(200);
    expect(asA.body.nextBefore).toBeNull();
    expect(asA.body.items).toEqual([
      expect.objectContaining({ id: bc.id, groupId: g, fromUserId: b.id, toUserId: c.id, withUserId: null, direction: null, createdBy: c.id }),
      expect.objectContaining({ id: ab.id, fromUserId: a.id, toUserId: b.id, withUserId: b.id, direction: 'paid' }),
    ]);
    const asB = (await send('get', `/v1/settlements?groupId=${g}`, b.id)).body.items;
    expect(asB).toEqual([
      expect.objectContaining({ id: bc.id, withUserId: c.id, direction: 'paid' }),
      expect.objectContaining({ id: ab.id, withUserId: a.id, direction: 'received' }),
    ]);
    const outsider = await user();
    expect((await send('get', `/v1/settlements?groupId=${g}`, outsider.id)).status).toBe(404);
    await sql('update group_members set left_at = now() where group_id = ? and user_id = ?', [g, c.id]);
    expect((await send('get', `/v1/settlements?groupId=${g}`, c.id)).status).toBe(404);
  });

  it('a group mate who is not in the settlement cannot delete it', async () => {
    const [a, b, c] = [await user(), await user(), await user()];
    const g = await group('Goa', a, b, c);
    const s = await settle(a, b, { groupId: g });
    expect((await send('delete', `/v1/settlements/${s.id}`, c.id)).status).toBe(404);
  });

  it('lists withUserId across groups and one-to-one, never another pair or a deleted one', async () => {
    const [a, b, c] = [await user(), await user(), await user()];
    await connect(a, b);
    await connect(a, c);
    const g = await group('Trip', a, b);
    const s1 = await settle(a, b, { occurredOn: '2026-12-02' });
    const s2 = await settle(b, a, { groupId: g, occurredOn: '2026-12-03', direction: 'received' });
    await settle(a, c);
    const gone = await settle(a, b, { occurredOn: '2026-12-04' });
    expect((await send('delete', `/v1/settlements/${gone.id}`, a.id)).status).toBe(204);
    const res = await send('get', `/v1/settlements?withUserId=${b.id}`, a.id);
    expect(res.body.items.map((i: { id: string }) => i.id)).toEqual([s2.id, s1.id]);
    expect(res.body.items.every((i: { deleted: boolean }) => !i.deleted)).toBe(true);
    // Both filters together narrow to that group.
    const both = await send('get', `/v1/settlements?withUserId=${b.id}&groupId=${g}`, a.id);
    expect(both.body.items.map((i: { id: string }) => i.id)).toEqual([s2.id]);
  });

  it('pages newest first by date, created time and id with a keyset cursor', async () => {
    const [a, b] = await pair();
    const old = await settle(a, b, { occurredOn: '2026-11-01' });
    const mid1 = await settle(a, b, { occurredOn: '2026-12-01' });
    const mid2 = await settle(a, b, { occurredOn: '2026-12-01' });
    const top = await settle(a, b, { occurredOn: '2026-12-10' });
    const first = await send('get', `/v1/settlements?withUserId=${b.id}&limit=2`, a.id);
    expect(first.body.items.map((i: { id: string }) => i.id)).toEqual([top.id, mid2.id]);
    expect(first.body.nextBefore).toEqual(expect.stringContaining('2026-12-01|'));
    const second = await send('get', `/v1/settlements?withUserId=${b.id}&limit=2&before=${encodeURIComponent(first.body.nextBefore)}`, a.id);
    expect(second.body.items.map((i: { id: string }) => i.id)).toEqual([mid1.id, old.id]);
    const third = await send('get', `/v1/settlements?withUserId=${b.id}&limit=2&before=${encodeURIComponent(second.body.nextBefore)}`, a.id);
    expect(third.body).toEqual({ items: [], nextBefore: null });
    // Default limit is 20: a short page has no cursor.
    expect((await send('get', `/v1/settlements?withUserId=${b.id}`, a.id)).body.nextBefore).toBeNull();
  });
});

describe('DELETE /v1/settlements/:id', () => {
  it('lets the recorder delete; a second delete is a 404', async () => {
    const [a, b] = await pair();
    const s = await settle(a, b);
    expect((await send('delete', `/v1/settlements/${s.id}`, a.id)).status).toBe(204);
    expect((await send('delete', `/v1/settlements/${s.id}`, a.id)).status).toBe(404);
    const row = (await sql('select deleted_at, deleted_by_id from settlements where id = ?', [s.id]))[0]!;
    expect(row.deleted_at).not.toBeNull();
    expect(row.deleted_by_id).toBe(a.id);
  });

  it('lets the counterpart delete; a stranger, a bad id and a missing id are 404', async () => {
    const [a, b] = await pair();
    const stranger = await user();
    const s = await settle(a, b);
    expect((await send('delete', `/v1/settlements/${s.id}`, stranger.id)).status).toBe(404);
    expect((await send('delete', '/v1/settlements/nope', a.id)).status).toBe(404);
    expect((await send('delete', `/v1/settlements/${crypto.randomUUID()}`, a.id)).status).toBe(404);
    expect((await request(app).delete(`/v1/settlements/${s.id}`)).status).toBe(401);
    expect((await send('delete', `/v1/settlements/${s.id}`, b.id)).status).toBe(204);
    expect((await send('delete', `/v1/settlements/${s.id}`, a.id)).status).toBe(404);
  });

  it('balances, group balances, summary and breakdown drop the deleted settlement', async () => {
    const [a, b] = await pair();
    const g = await group('Flat', a, b);
    const split = await send('post', '/v1/splits', a.id, {
      groupId: g,
      paise: 10000,
      payerUserId: a.id,
      shares: [
        { userId: a.id, paise: 4000 },
        { userId: b.id, paise: 6000 },
      ],
    });
    expect(split.status).toBe(201);
    const s = await settle(b, a, { groupId: g, paise: 2500 });
    const month = '2026-12';
    expect(await net(a, b)).toBe(3500);
    expect((await send('get', '/v1/balances/summary?month=' + month, a.id)).body).toMatchObject({ owedToYouPaise: 3500, youOwePaise: 0 });
    expect((await send('get', '/v1/balances/breakdown', a.id)).body[0]).toMatchObject({ netPaise: 3500, parts: [{ groupId: g, netPaise: 3500 }] });
    expect((await send('delete', `/v1/settlements/${s.id}`, a.id)).status).toBe(204);
    expect(await net(a, b)).toBe(6000);
    expect(await net(b, a)).toBe(-6000);
    expect((await send('get', '/v1/balances/summary?month=' + month, a.id)).body).toMatchObject({ owedToYouPaise: 6000, youOwePaise: 0 });
    expect((await send('get', '/v1/balances/breakdown', b.id)).body[0]).toMatchObject({ netPaise: -6000, parts: [{ groupId: g, netPaise: -6000 }] });
    expect((await send('get', `/v1/settlements?groupId=${g}`, a.id)).body.items).toEqual([]);
  });

  it('a fully settled pair owes again after the settlement is removed', async () => {
    const [a, b] = await pair();
    const s = await settle(a, b, { paise: 700 });
    expect(await net(a, b)).toBe(700);
    await send('delete', `/v1/settlements/${s.id}`, b.id);
    expect(await net(a, b)).toBe(0);
    expect((await send('get', '/v1/balances/breakdown', a.id)).body).toEqual([]);
  });
});

describe('GET /v1/settlements/:id', () => {
  it('shows a party the settlement from their view, deleted ones included', async () => {
    const [a, b] = await pair();
    const s = await settle(a, b);
    expect((await send('get', `/v1/settlements/${s.id}`, a.id)).body).toMatchObject({ id: s.id, direction: 'paid', deleted: false });
    expect((await send('get', `/v1/settlements/${s.id}`, b.id)).body).toMatchObject({ direction: 'received' });
    await send('delete', `/v1/settlements/${s.id}`, a.id);
    expect((await send('get', `/v1/settlements/${s.id}`, b.id)).body).toMatchObject({ id: s.id, deleted: true });
  });

  it('lets a current group member see a group settlement; strangers, a bad id and a missing id get 404', async () => {
    const [a, b, c] = [await user(), await user(), await user()];
    const g = await group('Goa', a, b, c);
    const s = await settle(a, b, { groupId: g });
    expect((await send('get', `/v1/settlements/${s.id}`, c.id)).body).toMatchObject({ id: s.id, direction: null, withUserId: null });
    expect((await send('get', `/v1/settlements/${s.id}`, (await user()).id)).status).toBe(404);
    const one = await pair();
    const solo = await settle(one[0], one[1]);
    expect((await send('get', `/v1/settlements/${solo.id}`, c.id)).status).toBe(404);
    expect((await send('get', '/v1/settlements/nope', a.id)).status).toBe(404);
    expect((await send('get', `/v1/settlements/${crypto.randomUUID()}`, a.id)).status).toBe(404);
  });
});

describe('push on settlement delete', () => {
  const lastJob = () => jobs[jobs.length - 1]!;

  it('tells the counterpart when the recorder deletes', async () => {
    const [a, b] = await pair();
    const s = await settle(a, b, { paise: 125050 });
    jobs.length = 0;
    await send('delete', `/v1/settlements/${s.id}`, a.id);
    expect(jobs).toHaveLength(1);
    expect(lastJob()).toEqual({
      userIds: [b.id],
      msg: { title: 'Fincy', body: 'Asha removed a ₹1,250.50 settle-up', data: { kind: 'settlement', settlementId: s.id } },
    });
  });

  it('tells the recorder when the counterpart deletes, and carries the group id', async () => {
    const [a, b] = [await user({ name: 'Asha' }), await user({ name: 'Ben' })];
    const g = await group('Goa', a, b);
    const s = await settle(a, b, { groupId: g, paise: 5000 });
    jobs.length = 0;
    await send('delete', `/v1/settlements/${s.id}`, b.id);
    expect(lastJob()).toEqual({
      userIds: [a.id],
      msg: { title: 'Fincy', body: 'Ben removed a ₹50 settle-up', data: { kind: 'settlement', settlementId: s.id, groupId: g } },
    });
  });

  it('sends nothing for a refused delete and never fails the request when push breaks', async () => {
    const [a, b] = await pair();
    const s = await settle(a, b);
    jobs.length = 0;
    await send('delete', `/v1/settlements/${s.id}`, (await user()).id);
    expect(jobs).toHaveLength(0);
    const errs = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    try {
      await expect(
        createSplitEvents(async () => undefined).settlementDeleted(db.orm.em.fork(), crypto.randomUUID(), crypto.randomUUID(), crypto.randomUUID(), 100),
      ).resolves.toBeUndefined();
      expect(errs).toHaveBeenCalledWith('push_event_failed');
      expect(await noSplitEvents.settlementDeleted(db.orm.em.fork(), 'x', 'y', 'z', 1)).toBeUndefined();
    } finally {
      errs.mockRestore();
    }
  });
});

describe('migration backfill', () => {
  it('settlements.occurred_on is not null and defaults to the IST day', async () => {
    const col = (
      await sql(
        `select is_nullable, column_default from information_schema.columns where table_name = 'settlements' and column_name = 'occurred_on'`,
      )
    )[0]!;
    expect(col.is_nullable).toBe('NO');
    expect(String(col.column_default)).toContain('Asia/Kolkata');
  });
});

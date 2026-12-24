import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { istDay } from '../../../src/modules/splits/splits.service.js';
import { GroupMemberSchema, GroupSchema, SplitTicketSchema } from '../../../src/modules/splits/splits.entity.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { testDb, type TestDb } from '../../support/db.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { createUser } from '../../support/users.js';
import { addMember } from '../../support/groups.js';

let db: TestDb;
let clock = new Date('2026-12-06T06:00:00Z');
let premium = new Set<string>();
const entitlements: EntitlementPort = {
  ...noPremium,
  isPremium: async (_em, id) => premium.has(id),
};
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
async function user(name?: string) {
  return createUser(db.orm.em.fork(), name ? { name } : {});
}
async function post(path: string, id: string, body: unknown) {
  return request(app).post(path).set('Authorization', await auth(id)).send(body as object);
}
async function get(path: string, id: string) {
  return request(app).get(path).set('Authorization', await auth(id));
}
/** One shared group (seeded directly: the API only adds people you are already connected to). */
async function connect(...users: { id: string }[]) {
  const em = db.orm.em.fork();
  const g = em.create(GroupSchema, { name: 'Link', createdBy: users[0]!.id } as never);
  for (const u of users) em.create(GroupMemberSchema, { group: g.id, user: u.id } as never);
  await em.flush();
}
const split = (me: string, other: string, extra: Record<string, unknown> = {}) => ({
  paise: 10000,
  payerUserId: me,
  shares: [
    { userId: me, paise: 5000 },
    { userId: other, paise: 5000 },
  ],
  ...extra,
});
async function backdatedTicket(id: string, issuedAt: Date) {
  const em = db.orm.em.fork();
  const t = em.create(SplitTicketSchema, { user: id, day: istDay(issuedAt), issuedAt } as never);
  await em.flush();
  return t.id;
}

describe('defaults', () => {
  it('works with the default clock and no premium (no deps injected)', async () => {
    const plain = createApp({ orm: db.orm, config: db.config });
    const a = await user();
    const b = await user();
    await connect(a, b);
    const res = await request(plain).post('/v1/splits').set('Authorization', await auth(a.id)).send(split(a.id, b.id));
    expect(res.status).toBe(201);
    await plain.locals.close();
  });
  it('a first ticket of the day reports 0 splits', async () => {
    const a = await user();
    expect((await post('/v1/splits/ticket', a.id, {})).body.splitsToday).toBe(0);
  });
});

describe('auth', () => {
  it('requires a token on every route', async () => {
    for (const [m, p] of [['get', '/v1/groups'], ['post', '/v1/splits'], ['get', '/v1/balances'], ['post', '/v1/settlements'], ['get', '/v1/referrals/me'], ['post', '/v1/splits/ticket']] as const) {
      expect((await request(app)[m](`${p}`)).status).toBe(401);
    }
  });
});

describe('groups', () => {
  it('creates, lists and reads a group; non-members get 404', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    await connect(a, b);
    const created = await post('/v1/groups', a.id, { name: ' Goa trip ', memberUserIds: [b.id, b.id, a.id] });
    expect(created.status).toBe(201);
    // The invitee is not a member until they accept.
    expect(created.body).toMatchObject({ name: 'Goa trip', memberCount: 1 });
    const gid = created.body.id as string;
    expect((await get('/v1/groups', b.id)).body.map((g: { id: string }) => g.id)).not.toContain(gid);
    await addMember(db.orm.em.fork(), gid, b.id);

    expect((await get('/v1/groups', b.id)).body[0]).toMatchObject({ id: gid, memberCount: 2 });
    expect((await get('/v1/groups', c.id)).body).toEqual([]);

    await post('/v1/splits', a.id, split(a.id, b.id, { groupId: gid, note: 'cab' }));
    await post('/v1/splits', a.id, split(a.id, b.id, { groupId: gid }));
    await post('/v1/groups', a.id, { name: 'Second', memberUserIds: [] });
    expect((await get('/v1/groups', a.id)).body.map((g: { name: string }) => g.name)).toEqual(['Second', 'Goa trip', 'Link']);
    const detail = await get(`/v1/groups/${gid}`, b.id);
    expect(detail.status).toBe(200);
    expect(detail.body.members.map((m: { userId: string }) => m.userId).sort()).toEqual([a.id, b.id].sort());
    expect(detail.body.expenses).toHaveLength(2);
    expect(detail.body.expenses.map((e: { note: string | null }) => e.note).map(String).sort()).toEqual(['cab', 'null']);
    expect(detail.body.balances).toMatchObject([{ userId: a.id, netPaise: -10000 }]);

    expect((await get(`/v1/groups/${gid}`, c.id)).status).toBe(404);
    expect((await get('/v1/groups/not-a-uuid', a.id)).status).toBe(404);
  });

  it('empty group detail has no expenses', async () => {
    const a = await user();
    const g = await post('/v1/groups', a.id, { name: 'Solo', memberUserIds: [] });
    const d = await get(`/v1/groups/${g.body.id}`, a.id);
    expect(d.body).toMatchObject({ expenses: [], balances: [] });
  });

  it('rejects non-user members (phone or name only) and unknown users with 400', async () => {
    const a = await user();
    for (const memberUserIds of [['+919876543210'], ['Rohan'], [{ name: 'Rohan', phone: '+919876543210' }]]) {
      expect((await post('/v1/groups', a.id, { name: 'x', memberUserIds })).status).toBe(400);
    }
    expect((await post('/v1/groups', a.id, { name: 'x', memberUserIds: [], phones: ['+91'] })).status).toBe(400);
    expect((await post('/v1/groups', a.id, { name: '', memberUserIds: [] })).status).toBe(400);
    const unknown = await post('/v1/groups', a.id, { name: 'x', memberUserIds: [crypto.randomUUID()] });
    expect(unknown.status).toBe(400);
    expect(unknown.body.error).toBe('invalid_members');
  });
});

describe('split validation', () => {
  it('rejects shares that do not sum, duplicates, non-participant creator, bad bodies', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const bad = await post('/v1/splits', a.id, { ...split(a.id, b.id), paise: 10001 });
    expect(bad.status).toBe(400);
    expect(bad.body.error).toBe('shares_mismatch');
    const dup = await post('/v1/splits', a.id, { paise: 100, payerUserId: a.id, shares: [{ userId: b.id, paise: 50 }, { userId: b.id, paise: 50 }] });
    expect(dup.body.error).toBe('duplicate_share');
    const outsider = await post('/v1/splits', c.id, split(a.id, b.id));
    expect(outsider.body.error).toBe('not_a_participant');
    expect((await post('/v1/splits', a.id, { ...split(a.id, b.id), paise: 1.5 })).status).toBe(400);
    expect((await post('/v1/splits', a.id, { ...split(a.id, b.id), extra: 1 })).status).toBe(400);
    expect((await post('/v1/splits', a.id, { ...split(a.id, b.id), shares: [] })).status).toBe(400);
    expect((await post('/v1/splits', a.id, split(a.id, crypto.randomUUID()))).body.error).toBe('invalid_members');
  });

  it('payer and every share user must be group members; caller must be a member', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    await connect(a, b);
    const g = (await post('/v1/groups', a.id, { name: 'g', memberUserIds: [b.id] })).body.id as string;
    await addMember(db.orm.em.fork(), g, b.id);
    expect((await post('/v1/splits', a.id, split(c.id, a.id, { groupId: g }))).body.error).toBe('invalid_members');
    expect((await post('/v1/splits', a.id, split(a.id, c.id, { groupId: g }))).body.error).toBe('invalid_members');
    expect((await post('/v1/splits', c.id, split(c.id, a.id, { groupId: g }))).status).toBe(404);
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { groupId: g }))).status).toBe(201);
  });

  it('group split added by a member outside the split succeeds (#171)', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    await connect(a, b, c);
    const g = (await post('/v1/groups', a.id, { name: 'g', memberUserIds: [b.id, c.id] })).body.id as string;
    await addMember(db.orm.em.fork(), g, b.id);
    await addMember(db.orm.em.fork(), g, c.id);
    const res = await post('/v1/splits', a.id, {
      groupId: g,
      paise: 1000,
      payerUserId: b.id,
      shares: [
        { userId: b.id, paise: 500 },
        { userId: c.id, paise: 500 },
      ],
    });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ payerUserId: b.id, createdBy: a.id });
    const balances = (await get('/v1/balances', c.id)).body as { userId: string; netPaise: number }[];
    expect(balances.find((x) => x.userId === b.id)?.netPaise).toBe(-500);
    expect(balances.find((x) => x.userId === a.id)).toBeUndefined();
    expect(((await get('/v1/balances', a.id)).body as unknown[]).length).toBe(0);
  });

  it('non-group split by a non-participant still fails', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    await connect(a, b, c);
    const res = await post('/v1/splits', a.id, {
      paise: 1000,
      payerUserId: b.id,
      shares: [
        { userId: b.id, paise: 500 },
        { userId: c.id, paise: 500 },
      ],
    });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('not_a_participant');
  });

  it('group split by a non-member still fails', async () => {
    const a = await user();
    const b = await user();
    const d = await user();
    await connect(a, b);
    const g = (await post('/v1/groups', a.id, { name: 'g', memberUserIds: [b.id] })).body.id as string;
    await addMember(db.orm.em.fork(), g, b.id);
    const res = await post('/v1/splits', d.id, split(a.id, b.id, { groupId: g }));
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('not_found');
  });

  it('saves a split without a group and returns the Split', async () => {
    const a = await user();
    const b = await user();
    await connect(a, b);
    const res = await post('/v1/splits', a.id, split(a.id, b.id, { note: 'lunch' }));
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ groupId: null, paise: 10000, note: 'lunch', payerUserId: a.id, createdBy: a.id });
    expect(res.body.shares).toHaveLength(2);
    expect((await post('/v1/splits', a.id, split(a.id, b.id))).body.note).toBeNull();
  });
});

describe('balances and settlements', () => {
  it('nets per pair, with settlements from both sides', async () => {
    const a = await user('Asha');
    const b = await user('Bina');
    const c = await user('Chet');
    await connect(a, b, c);
    await post('/v1/splits', a.id, split(a.id, b.id)); // b owes a 5000
    await post('/v1/splits', b.id, { paise: 2000, payerUserId: b.id, shares: [{ userId: a.id, paise: 2000 }] }); // a owes b 2000
    await post('/v1/splits', a.id, { paise: 900, payerUserId: a.id, shares: [{ userId: c.id, paise: 900 }] });
    expect((await get('/v1/balances', a.id)).body).toMatchObject([
      { userId: b.id, name: 'Bina', netPaise: 3000 },
      { userId: c.id, name: 'Chet', netPaise: 900 },
    ]);
    expect((await get('/v1/balances', b.id)).body).toMatchObject([{ userId: a.id, netPaise: -3000 }]);

    const s = await post('/v1/settlements', b.id, { withUserId: a.id, paise: 3000, direction: 'paid' });
    expect(s.status).toBe(201);
    expect(s.body).toMatchObject({ withUserId: a.id, paise: 3000, direction: 'paid' });
    expect((await get('/v1/balances', a.id)).body).toMatchObject([{ userId: c.id, netPaise: 900 }]);
    expect((await get('/v1/balances', b.id)).body).toEqual([]);

    await post('/v1/settlements', a.id, { withUserId: c.id, paise: 400, direction: 'received' });
    expect((await get('/v1/balances', a.id)).body).toMatchObject([{ userId: c.id, netPaise: 500 }]);
    expect((await get('/v1/balances', c.id)).body).toMatchObject([{ userId: a.id, netPaise: -500 }]);
  });

  it('validates settlements', async () => {
    const a = await user();
    for (const body of [
      { withUserId: a.id, paise: 1, direction: 'paid' },
      { withUserId: crypto.randomUUID(), paise: 1, direction: 'paid' },
    ]) {
      expect((await post('/v1/settlements', a.id, body)).status).toBe(400);
    }
    expect((await post('/v1/settlements', a.id, { withUserId: a.id, paise: 0, direction: 'paid' })).status).toBe(400);
  });
});

describe('strangers cannot write into other users balances (not_connected)', () => {
  it('a non-group split with someone who shares no group is 403, and nothing is saved', async () => {
    const a = await user();
    const stranger = await user();
    const res = await post('/v1/splits', a.id, split(a.id, stranger.id));
    expect(res.status).toBe(403);
    expect(res.body.error).toBe('not_connected');
    expect((await get('/v1/balances', stranger.id)).body).toEqual([]);
    expect((await get('/v1/balances', a.id)).body).toEqual([]);
  });

  it('every other participant must be connected, not just one', async () => {
    const a = await user();
    const b = await user();
    const stranger = await user();
    await connect(a, b);
    const three = {
      paise: 9000,
      payerUserId: a.id,
      shares: [a, b, stranger].map((u) => ({ userId: u.id, paise: 3000 })),
    };
    expect((await post('/v1/splits', a.id, three)).body.error).toBe('not_connected');
  });

  it('a split only between the caller and a group mate, and a solo split, still work', async () => {
    const a = await user();
    const b = await user();
    await connect(a, b);
    expect((await post('/v1/splits', a.id, split(a.id, b.id))).status).toBe(201);
    const solo = { paise: 100, payerUserId: a.id, shares: [{ userId: a.id, paise: 100 }] };
    expect((await post('/v1/splits', a.id, solo)).status).toBe(201);
  });

  it('a non-group settlement with a stranger is 403; with a group mate it works', async () => {
    const a = await user();
    const b = await user();
    const stranger = await user();
    await connect(a, b);
    const refused = await post('/v1/settlements', a.id, { withUserId: stranger.id, paise: 500, direction: 'paid' });
    expect(refused.status).toBe(403);
    expect(refused.body.error).toBe('not_connected');
    expect((await get('/v1/balances', stranger.id)).body).toEqual([]);
    expect((await post('/v1/settlements', a.id, { withUserId: b.id, paise: 500, direction: 'paid' })).status).toBe(201);
  });

  it('the connection is symmetric: the group mate can settle back', async () => {
    const a = await user();
    const b = await user();
    await connect(a, b);
    expect((await post('/v1/settlements', b.id, { withUserId: a.id, paise: 1, direction: 'received' })).status).toBe(201);
  });
});

describe('adding people to a group is by invite, not by connection', () => {
  it('a stranger id gets an invite (consent), not membership; the creator is the only member', async () => {
    const a = await user();
    const stranger = await user();
    const made = await post('/v1/groups', a.id, { name: 'Nope', memberUserIds: [stranger.id] });
    expect(made.status).toBe(201);
    expect(made.body.memberCount).toBe(1);
    expect((await get('/v1/groups', stranger.id)).body).toEqual([]);
    const invites = (await get('/v1/invites', stranger.id)).body;
    expect(invites.incoming).toMatchObject([{ groupId: made.body.id, groupName: 'Nope', status: 'pending', inviter: { userId: a.id } }]);
  });
});

describe('group settlements', () => {
  it('nets a group settlement in the group and overall views; members only', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    await connect(a, b);
    const g = (await post('/v1/groups', a.id, { name: 'g', memberUserIds: [b.id] })).body.id as string;
    await addMember(db.orm.em.fork(), g, b.id);
    await post('/v1/splits', a.id, split(a.id, b.id, { groupId: g })); // b owes a 5000
    const s = await post('/v1/settlements', b.id, { withUserId: a.id, paise: 5000, direction: 'paid', groupId: g });
    expect(s.status).toBe(201);
    expect(s.body.groupId).toBe(g);
    expect((await get(`/v1/groups/${g}`, a.id)).body.balances).toEqual([]);
    expect((await get(`/v1/groups/${g}`, b.id)).body.balances).toEqual([]);
    expect((await get('/v1/balances', a.id)).body).toEqual([]);
    // a settlement outside the group does not touch the group view
    await post('/v1/settlements', b.id, { withUserId: a.id, paise: 100, direction: 'paid' });
    expect((await get(`/v1/groups/${g}`, a.id)).body.balances).toEqual([]);
    expect((await get('/v1/balances', a.id)).body).toMatchObject([{ userId: b.id, netPaise: -100 }]);
    // non-members of the group are refused
    expect((await post('/v1/settlements', c.id, { withUserId: a.id, paise: 1, direction: 'paid', groupId: g })).status).toBe(403);
    expect((await post('/v1/settlements', a.id, { withUserId: c.id, paise: 1, direction: 'paid', groupId: g })).status).toBe(403);
  });
});

describe('ticket purge', () => {
  it('deletes tickets from earlier IST days when a ticket is issued', async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const old = await backdatedTicket(a.id, new Date('2026-12-05T06:00:00Z'));
    const today = await backdatedTicket(a.id, new Date('2026-12-06T05:00:00Z'));
    await post('/v1/splits/ticket', a.id, {});
    const left = (await db.orm.em.fork().find(SplitTicketSchema, { user: a.id })).map((t) => t.id);
    expect(left).toContain(today);
    expect(left).not.toContain(old);
  });
});

describe('GET /v1/splits/allowance', () => {
  it('open for splits 1-3, wait for 4-5, limit from the 6th; premium is always open; a new IST day resets', async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const b = await user();
    await connect(a, b);
    const allowance = async () => (await get('/v1/splits/allowance', a.id)).body;
    const seen: unknown[] = [];
    for (let i = 0; i < 5; i++) {
      seen.push(await allowance());
      let extra = {};
      if (i >= 3) {
        const { ticket } = (await post('/v1/splits/ticket', a.id, {})).body;
        clock = new Date(clock.getTime() + 10_000);
        extra = { ticket, waited: true };
      }
      expect((await post('/v1/splits', a.id, split(a.id, b.id, extra))).status).toBe(201);
    }
    seen.push(await allowance());
    expect(seen).toEqual(['open', 'open', 'open', 'wait', 'wait', 'limit'].map((step, splitsToday) => ({ step, splitsToday })));

    premium = new Set([a.id]);
    expect(await allowance()).toEqual({ step: 'open', splitsToday: 5 });
    premium = new Set();

    // 18:30 UTC is midnight in IST.
    clock = new Date('2026-12-06T18:29:59Z');
    expect(await allowance()).toEqual({ step: 'limit', splitsToday: 5 });
    clock = new Date('2026-12-06T18:30:00Z');
    expect(await allowance()).toEqual({ step: 'open', splitsToday: 0 });
    clock = new Date('2026-12-06T06:00:00Z');
  });

  it('needs sign-in and is rate limited', async () => {
    expect((await request(app).get('/v1/splits/allowance')).status).toBe(401);
    const a = await user();
    for (let i = 0; i < 30; i++) expect((await get('/v1/splits/allowance', a.id)).status).toBe(200);
    expect((await get('/v1/splits/allowance', a.id)).status).toBe(429);
  });
});

describe('daily split limit (#65)', () => {
  it('splits 1-3 save; 4 needs waited + old ticket; 6 is 402; ticket is one-shot', async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const b = await user();
    await connect(a, b);
    for (let i = 0; i < 3; i++) expect((await post('/v1/splits', a.id, split(a.id, b.id))).status).toBe(201);

    const none = await post('/v1/splits', a.id, split(a.id, b.id));
    expect(none.status).toBe(409);
    expect(none.body).toMatchObject({ error: 'countdown_required', splitsToday: 3 });

    const ticket = (await post('/v1/splits/ticket', a.id, {})).body;
    expect(ticket).toMatchObject({ issuedAt: clock.toISOString(), splitsToday: 3 });
    // not waited
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { ticket: ticket.ticket }))).status).toBe(409);
    // too early (0 s)
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { ticket: ticket.ticket, waited: true }))).status).toBe(409);
    // 9 s: still too early
    clock = new Date(clock.getTime() + 9000);
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { ticket: ticket.ticket, waited: true }))).status).toBe(409);
    // 10 s: ok
    clock = new Date(clock.getTime() + 1000);
    const ok = await post('/v1/splits', a.id, split(a.id, b.id, { ticket: ticket.ticket, waited: true }));
    expect(ok.status).toBe(201);
    // ticket cannot be reused
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { ticket: ticket.ticket, waited: true }))).status).toBe(409);
    // 5th with a second ticket
    const t2 = await backdatedTicket(a.id, new Date(clock.getTime() - 20000));
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { ticket: t2, waited: true }))).status).toBe(201);
    // 6th: blocked even with a valid ticket
    const t3 = await backdatedTicket(a.id, new Date(clock.getTime() - 20000));
    const blocked = await post('/v1/splits', a.id, split(a.id, b.id, { ticket: t3, waited: true }));
    expect(blocked.status).toBe(402);
    expect(blocked.body).toMatchObject({ error: 'split_limit', splitsToday: 5 });
  });

  it("another user's ticket and a malformed ticket do not work", async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const b = await user();
    await connect(a, b);
    for (let i = 0; i < 3; i++) await post('/v1/splits', a.id, split(a.id, b.id));
    const theirs = await backdatedTicket(b.id, new Date(clock.getTime() - 60000));
    const res = await post('/v1/splits', a.id, split(a.id, b.id, { ticket: theirs, waited: true }));
    expect(res.status).toBe(409);
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { ticket: 'nope', waited: true }))).status).toBe(400);
  });

  it('a ticket from a previous IST day does not count', async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const b = await user();
    await connect(a, b);
    for (let i = 0; i < 3; i++) await post('/v1/splits', a.id, split(a.id, b.id));
    const old = await backdatedTicket(a.id, new Date('2026-12-05T06:00:00Z'));
    expect((await post('/v1/splits', a.id, split(a.id, b.id, { ticket: old, waited: true }))).status).toBe(409);
  });

  it('premium is unlimited', async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const b = await user();
    await connect(a, b);
    premium.add(a.id);
    for (let i = 0; i < 7; i++) expect((await post('/v1/splits', a.id, split(a.id, b.id))).status).toBe(201);
    expect((await post('/v1/splits/ticket', a.id, {})).body.splitsToday).toBe(7);
  });

  it('resets at IST midnight (18:30 UTC)', async () => {
    const a = await user();
    const b = await user();
    await connect(a, b);
    clock = new Date('2026-12-06T18:29:59Z');
    for (let i = 0; i < 3; i++) expect((await post('/v1/splits', a.id, split(a.id, b.id))).status).toBe(201);
    expect((await post('/v1/splits', a.id, split(a.id, b.id))).status).toBe(409);
    clock = new Date('2026-12-06T18:30:00Z');
    for (let i = 0; i < 3; i++) expect((await post('/v1/splits', a.id, split(a.id, b.id))).status).toBe(201);
    expect((await post('/v1/splits/ticket', a.id, {})).body.splitsToday).toBe(3);
    expect(istDay(new Date('2026-12-06T18:29:59Z'))).toBe('2026-12-06');
    expect(istDay(new Date('2026-12-06T18:30:00Z'))).toBe('2026-12-07');
  });

  it('6 parallel posts on a free account: exactly 3 succeed without tickets', async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const b = await user();
    await connect(a, b);
    const results = await Promise.all(Array.from({ length: 6 }, () => post('/v1/splits', a.id, split(a.id, b.id))));
    const statuses = results.map((r) => r.status);
    expect(statuses.filter((s) => s === 201)).toHaveLength(3);
    expect(statuses.filter((s) => s === 409)).toHaveLength(3);
    expect((await get('/v1/balances', a.id)).body).toMatchObject([{ netPaise: 15000 }]);
  });

  it('parallel posts at count 5 never exceed the limit', async () => {
    clock = new Date('2026-12-06T06:00:00Z');
    const a = await user();
    const b = await user();
    await connect(a, b);
    premium.add(a.id);
    for (let i = 0; i < 5; i++) await post('/v1/splits', a.id, split(a.id, b.id));
    premium.delete(a.id);
    const results = await Promise.all(Array.from({ length: 4 }, () => post('/v1/splits', a.id, split(a.id, b.id))));
    expect(results.every((r) => r.status === 402)).toBe(true);
  });
});

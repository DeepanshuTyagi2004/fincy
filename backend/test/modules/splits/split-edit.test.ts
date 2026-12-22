import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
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
const user = () => createUser(db.orm.em.fork());
const send = async (method: 'get' | 'post' | 'patch' | 'delete', path: string, id: string, body?: unknown) => {
  const r = request(app)[method](path).set('Authorization', await auth(id));
  return body === undefined ? r : r.send(body as object);
};
/** A group seeded directly (the API only adds connected people). */
async function group(...users: { id: string }[]) {
  const em = db.orm.em.fork();
  const g = em.create(GroupSchema, { name: 'G', createdBy: users[0]!.id } as never);
  for (const u of users) em.create(GroupMemberSchema, { group: g.id, user: u.id } as never);
  await em.flush();
  return g.id;
}
const body = (payer: string, other: string, extra: Record<string, unknown> = {}) => ({
  paise: 10000,
  payerUserId: payer,
  shares: [
    { userId: payer, paise: 5000 },
    { userId: other, paise: 5000 },
  ],
  ...extra,
});
async function make(id: string, b: unknown) {
  const res = await send('post', '/v1/splits', id, b);
  expect(res.status).toBe(201);
  return res.body as { id: string; createdAt: string };
}
const count = async (id: string) =>
  (await db.orm.em.fork().execute('select coalesce(sum(count), 0) as n from split_counters where user_id = ?', [id] as never[]))[0]!.n;

describe('empty edit', () => {
  it('changes nothing: no updatedBy, and a stranger still gets 404', async () => {
    const a = await user();
    const b = await user();
    const stranger = await user();
    const gid = await group(a, b);
    const made = await make(a.id, body(a.id, b.id, { groupId: gid }));
    const res = await send('patch', `/v1/splits/${made.id}`, a.id, {});
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ id: made.id, updatedBy: null });
    expect((await send('patch', `/v1/splits/${made.id}`, stranger.id, {})).status).toBe(404);
  });
});

describe('create', () => {
  it('stores occurredOn and defaults to IST today', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    clock = new Date('2026-12-11T20:00:00Z');
    const s = await send('post', '/v1/splits', a.id, body(a.id, b.id, { groupId: gid }));
    expect(s.body).toMatchObject({ occurredOn: '2026-12-12', deleted: false, deletedBy: null, updatedBy: null, fileIds: [], groupId: gid });
    const explicit = await send('post', '/v1/splits', a.id, body(a.id, b.id, { groupId: gid, occurredOn: '2026-12-13' }));
    expect(explicit.body).toMatchObject({ occurredOn: '2026-12-13', fileIds: [] });
    clock = new Date('2026-12-12T06:00:00Z');
  });

  it('rejects future, ancient, malformed and impossible occurredOn', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    for (const occurredOn of ['2026-12-20', '1999-12-31', 'abc', '2026-02-30', '2026-13-01']) {
      const res = await send('post', '/v1/splits', a.id, body(a.id, b.id, { groupId: gid, occurredOn }));
      expect(res.status, occurredOn).toBe(400);
      expect(res.body.error).toBe('bad_request');
    }
    expect((await send('post', '/v1/splits', a.id, body(a.id, b.id, { groupId: gid, occurredOn: '2000-01-01' }))).status).toBe(201);
  });

  it('rejects more than 4 fileIds', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const ids = Array.from({ length: 5 }, () => crypto.randomUUID());
    expect((await send('post', '/v1/splits', a.id, body(a.id, b.id, { groupId: gid, fileIds: ids }))).status).toBe(400);
  });

  it('note up to 1000 chars accepted, 1001 rejected', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    expect((await send('post', '/v1/splits', a.id, body(a.id, b.id, { groupId: gid, note: 'x'.repeat(1000) }))).status).toBe(201);
    expect((await send('post', '/v1/splits', a.id, body(a.id, b.id, { groupId: gid, note: 'x'.repeat(1001) }))).status).toBe(400);
  });
});

describe('get, edit, delete', () => {
  it('group member who is not a participant can edit and delete a group split', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const gid = await group(a, b, c);
    const s = await make(a.id, body(a.id, b.id, { groupId: gid }));
    const edited = await send('patch', `/v1/splits/${s.id}`, c.id, { note: 'fixed', occurredOn: '2026-12-01' });
    expect(edited.status).toBe(200);
    expect(edited.body).toMatchObject({ note: 'fixed', occurredOn: '2026-12-01', updatedBy: c.id, createdBy: a.id });
    expect((await send('get', `/v1/splits/${s.id}`, c.id)).body.note).toBe('fixed');
    expect((await send('delete', `/v1/splits/${s.id}`, c.id)).status).toBe(204);
  });

  it('outsider gets 404 on get, patch and delete; bad id is 404', async () => {
    const a = await user();
    const b = await user();
    const out = await user();
    const gid = await group(a, b);
    const s = await make(a.id, body(a.id, b.id, { groupId: gid }));
    expect((await send('get', `/v1/splits/${s.id}`, out.id)).status).toBe(404);
    expect((await send('patch', `/v1/splits/${s.id}`, out.id, { note: 'x' })).status).toBe(404);
    expect((await send('delete', `/v1/splits/${s.id}`, out.id)).status).toBe(404);
    expect((await send('get', '/v1/splits/nope', a.id)).status).toBe(404);
  });

  it('non-group split: payer and share-holder see it, others do not; edit re-checks participants', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    await group(a, b);
    const s = await make(a.id, body(a.id, b.id));
    expect((await send('get', `/v1/splits/${s.id}`, b.id)).status).toBe(200);
    expect((await send('get', `/v1/splits/${s.id}`, c.id)).status).toBe(404);
    // c is not connected to a: edit to include c is refused
    const bad = await send('patch', `/v1/splits/${s.id}`, a.id, { paise: 10000, shares: [{ userId: a.id, paise: 5000 }, { userId: c.id, paise: 5000 }] });
    expect(bad.status).toBe(403);
    // caller cannot remove themselves from a non-group split
    const gone = await send('patch', `/v1/splits/${s.id}`, a.id, { paise: 10000, payerUserId: b.id, shares: [{ userId: b.id, paise: 10000 }] });
    expect(gone.body.error).toBe('not_a_participant');
    const ok = await send('patch', `/v1/splits/${s.id}`, b.id, { payerUserId: b.id });
    expect(ok.body.payerUserId).toBe(b.id);
  });

  it('edit with shares not summing to paise gives 400 shares_mismatch', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const s = await make(a.id, body(a.id, b.id, { groupId: gid }));
    const res = await send('patch', `/v1/splits/${s.id}`, a.id, { paise: 9000, shares: [{ userId: a.id, paise: 5000 }, { userId: b.id, paise: 5000 }] });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('shares_mismatch');
  });

  it('paise without shares, or the reverse, gives 400 bad_request; bad fields too', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const s = await make(a.id, body(a.id, b.id, { groupId: gid }));
    for (const patch of [{ paise: 100 }, { shares: [{ userId: a.id, paise: 10000 }] }, { occurredOn: '2099-01-01' }, { extra: 1 }, { fileIds: [1] }]) {
      const res = await send('patch', `/v1/splits/${s.id}`, a.id, patch);
      expect(res.status).toBe(400);
      expect(res.body.error).toBe('bad_request');
    }
  });

  it('edit replaces shares, can clear the note, and refuses a non-member in a group', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const out = await user();
    const gid = await group(a, b, c);
    const s = await make(a.id, body(a.id, b.id, { groupId: gid, note: 'hi' }));
    const res = await send('patch', `/v1/splits/${s.id}`, a.id, {
      paise: 9000,
      note: null,
      shares: [{ userId: a.id, paise: 3000 }, { userId: b.id, paise: 3000 }, { userId: c.id, paise: 3000 }],
    });
    expect(res.body).toMatchObject({ paise: 9000, note: null });
    expect(res.body.shares).toHaveLength(3);
    const bad = await send('patch', `/v1/splits/${s.id}`, a.id, { paise: 10000, shares: [{ userId: a.id, paise: 5000 }, { userId: out.id, paise: 5000 }] });
    expect(bad.body.error).toBe('invalid_members');
  });

  it('edit does not change split_counters', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const s = await make(a.id, body(a.id, b.id, { groupId: gid }));
    const before = await count(a.id);
    await send('patch', `/v1/splits/${s.id}`, a.id, { paise: 8000, shares: [{ userId: a.id, paise: 4000 }, { userId: b.id, paise: 4000 }] });
    await send('delete', `/v1/splits/${s.id}`, a.id);
    expect(await count(a.id)).toBe(before);
    expect(Number(before)).toBe(1);
  });

  it('deleted split leaves balances and lists but get returns deleted:true, deletedBy', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const s = await make(a.id, body(a.id, b.id, { groupId: gid }));
    expect((await send('get', '/v1/balances', a.id)).body).toMatchObject([{ userId: b.id, netPaise: 5000 }]);
    expect((await send('delete', `/v1/splits/${s.id}`, b.id)).status).toBe(204);
    expect((await send('get', '/v1/balances', a.id)).body).toEqual([]);
    const detail = await send('get', `/v1/groups/${gid}`, a.id);
    expect(detail.body.expenses).toEqual([]);
    expect(detail.body.nextBefore).toBeNull();
    expect((await send('get', `/v1/splits?groupId=${gid}`, a.id)).body.items).toEqual([]);
    const got = await send('get', `/v1/splits/${s.id}`, a.id);
    expect(got.body).toMatchObject({ deleted: true, deletedBy: b.id });
    expect((await send('patch', `/v1/splits/${s.id}`, a.id, { note: 'x' })).status).toBe(404);
    expect((await send('delete', `/v1/splits/${s.id}`, a.id)).status).toBe(404);
  });
});

describe('list', () => {
  it('pages with nextBefore', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    for (let i = 0; i < 25; i++) await make(a.id, body(a.id, b.id, { groupId: gid, occurredOn: i < 3 ? '2026-12-01' : '2026-12-10', note: `n${i}` }));
    const first = await send('get', `/v1/splits?groupId=${gid}&limit=20`, a.id);
    expect(first.body.items).toHaveLength(20);
    expect(first.body.nextBefore).toMatch(/^2026-12-10\|.+\|[0-9a-f-]{36}$/);
    const second = await send('get', `/v1/splits?groupId=${gid}&limit=20&before=${encodeURIComponent(first.body.nextBefore)}`, a.id);
    expect(second.body.items).toHaveLength(5);
    expect(second.body.nextBefore).toBeNull();
    const ids = new Set([...first.body.items, ...second.body.items].map((x: { id: string }) => x.id));
    expect(ids.size).toBe(25);
    expect(second.body.items.slice(-3).every((x: { occurredOn: string }) => x.occurredOn === '2026-12-01')).toBe(true);
    const detail = await send('get', `/v1/groups/${gid}`, a.id);
    expect(detail.body.expenses).toHaveLength(20);
    expect(detail.body.nextBefore).toBe(first.body.nextBefore);
  });

  it('withUserId returns group and non-group splits shared by both', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const gid = await group(a, b);
    await group(a, c);
    const inGroup = await make(a.id, body(a.id, b.id, { groupId: gid }));
    const direct = await make(a.id, body(b.id, a.id));
    await make(a.id, body(a.id, c.id));
    const res = await send('get', `/v1/splits?withUserId=${b.id}`, a.id);
    expect(res.body.items.map((x: { id: string }) => x.id).sort()).toEqual([inGroup.id, direct.id].sort());
    expect((await send('get', `/v1/splits?withUserId=${b.id}&groupId=${gid}`, a.id)).body.items).toHaveLength(1);
  });

  it('list withUserId excludes group splits where caller is only a member', async () => {
    const a = await user();
    const b = await user();
    const c = await user();
    const gid = await group(a, b, c);
    const mine = await make(a.id, body(a.id, b.id, { groupId: gid }));
    await make(b.id, body(b.id, c.id, { groupId: gid }));
    const res = await send('get', `/v1/splits?withUserId=${b.id}`, a.id);
    expect(res.body.items.map((x: { id: string }) => x.id)).toEqual([mine.id]);
  });

  it('rejects missing filter, bad query, bad cursor and non-member groups', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const out = await user();
    const bads = [
      '/v1/splits',
      `/v1/splits?groupId=${gid}&limit=0`,
      `/v1/splits?groupId=${gid}&limit=51`,
      `/v1/splits?groupId=${gid}&x=1`,
      `/v1/splits?groupId=${gid}&before=garbage`,
      `/v1/splits?groupId=${gid}&before=2026-12-01|nope|${crypto.randomUUID()}`,
      `/v1/splits?groupId=${gid}&before=2026-12-01|2026-12-01T00:00:00.000Z|bad`,
      `/v1/splits?groupId=${gid}&before=2026-12-01|2026-12-01T00:00:00.000Z|${crypto.randomUUID()}|extra`,
    ];
    for (const p of bads) expect((await send('get', p, a.id)).status, p).toBe(400);
    expect((await send('get', `/v1/splits?groupId=${gid}`, out.id)).status).toBe(404);
  });
});

describe('summary', () => {
  it('sums lent, borrowed and net owed for the month', async () => {
    const a = await user();
    const b = await user();
    await group(a, b);
    await make(a.id, { paise: 500000, payerUserId: a.id, occurredOn: '2026-12-05', shares: [{ userId: a.id, paise: 100000 }, { userId: b.id, paise: 400000 }] });
    await make(b.id, { paise: 30000, payerUserId: b.id, occurredOn: '2026-11-30', shares: [{ userId: a.id, paise: 15000 }, { userId: b.id, paise: 15000 }] });
    const res = await send('get', '/v1/balances/summary?month=2026-12', a.id);
    expect(res.body).toEqual({ owedToYouPaise: 400000 - 15000, youOwePaise: 0, lentThisMonthPaise: 400000, borrowedThisMonthPaise: 0 });
    const nov = await send('get', '/v1/balances/summary?month=2026-11', a.id);
    expect(nov.body).toMatchObject({ lentThisMonthPaise: 0, borrowedThisMonthPaise: 15000 });
    const bees = await send('get', '/v1/balances/summary?month=2026-12', b.id);
    expect(bees.body).toMatchObject({ owedToYouPaise: 0, youOwePaise: 385000, borrowedThisMonthPaise: 400000 });
  });

  it('rejects month 2026-13 and missing month', async () => {
    const a = await user();
    expect((await send('get', '/v1/balances/summary?month=2026-13', a.id)).status).toBe(400);
    expect((await send('get', '/v1/balances/summary', a.id)).status).toBe(400);
  });
});

describe('two edits at once', () => {
  it('never saves shares that do not add up to the amount (#59)', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const made = await make(a.id, body(a.id, b.id, { groupId: gid }));
    const shares = (mine: number, theirs: number) => [
      { userId: a.id, paise: mine },
      { userId: b.id, paise: theirs },
    ];
    // Both edits are sent while the row is locked, so both have started before either saves.
    let release!: () => void;
    let held!: () => void;
    const gate = new Promise<void>((r) => (release = r));
    const locked = new Promise<void>((r) => (held = r));
    const lock = db.orm.em.fork().transactional(async (em) => {
      await em.execute('select 1 from splits where id = ? for update', [made.id] as never[]);
      held();
      await gate;
    });
    await locked;
    const waiting = async (n: number) => {
      for (;;) {
        const [r] = (await db.orm.em.fork().execute(
          "select count(*) as n from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'",
        )) as { n: string }[];
        if (Number(r!.n) >= n) return;
        await new Promise((done) => setTimeout(done, 20));
      }
    };
    const first = send('patch', `/v1/splits/${made.id}`, a.id, { paise: 20000, shares: shares(10000, 10000) }).then((r) => r);
    await waiting(1);
    // The same amount as before the first edit, divided differently.
    const second = send('patch', `/v1/splits/${made.id}`, b.id, { paise: 10000, shares: shares(7000, 3000) }).then((r) => r);
    await waiting(2);
    release();
    await lock;
    expect((await first).status).toBe(200);
    expect((await second).status).toBe(200);
    const saved = (await send('get', `/v1/splits/${made.id}`, a.id)).body as { paise: number; shares: { paise: number }[] };
    expect(saved.paise).toBe(saved.shares.reduce((sum, x) => sum + x.paise, 0));
    expect(saved.paise).toBe(10000);
  });
});

describe('updatedAt', () => {
  it('moves on every edit, shares-only ones too, so a phone can drop an older answer (#42)', async () => {
    const a = await user();
    const b = await user();
    const gid = await group(a, b);
    const made = (await make(a.id, body(a.id, b.id, { groupId: gid }))) as { id: string; createdAt: string; updatedAt?: string };
    const edit = async (mine: number) => {
      await new Promise((done) => setTimeout(done, 5));
      const res = await send('patch', `/v1/splits/${made.id}`, a.id, {
        paise: 10000,
        shares: [
          { userId: a.id, paise: mine },
          { userId: b.id, paise: 10000 - mine },
        ],
      });
      return res.body.updatedAt as string;
    };
    const one = await edit(6000);
    const two = await edit(7000);
    expect(made.updatedAt! < one).toBe(true);
    expect(one < two).toBe(true);
  });
});

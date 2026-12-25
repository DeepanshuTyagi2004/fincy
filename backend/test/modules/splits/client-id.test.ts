import pg from 'pg';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { noPremium } from '../../../src/modules/ports.js';
import { createSplitEvents, type PushJob } from '../../../src/modules/push/push.service.js';
import { ConnectionSchema } from '../../../src/modules/splits/splits.entity.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
const jobs: PushJob[] = [];
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({
    orm: db.orm,
    config: db.config,
    deps: {
      splits: {
        entitlements: noPremium,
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

const sql = async (q: string, params: unknown[] = []) => (await db.orm.em.fork().execute(q, params as never[])) as unknown as Record<string, unknown>[];

async function pair() {
  const em = db.orm.em.fork();
  const a = await createUser(em, { name: 'Asha' });
  const b = await createUser(em, { name: 'Ben' });
  const [x, y] = [a.id, b.id].sort() as [string, string];
  em.create(ConnectionSchema, { userA: x, userB: y } as never);
  await em.flush();
  return [a, b] as const;
}

const post = async (path: string, userId: string, body: object) =>
  request(app)
    .post(path)
    .set('Authorization', `Bearer ${await signAccessToken(db.config, userId)}`)
    .send(body);

/** Sends both requests while `table` refuses inserts, so both get past any earlier read before either saves. */
async function race(table: string, send: () => Promise<request.Response>) {
  const holder = new pg.Client({ connectionString: db.url });
  await holder.connect();
  try {
    await holder.query('begin');
    await holder.query(`lock table ${table} in exclusive mode`);
    const both = Promise.all([send(), send()]);
    let answered = false;
    void both.finally(() => (answered = true));
    for (let waiting = 0; waiting < 2 && !answered; ) {
      await new Promise((r) => setTimeout(r, 20));
      // pg_stat_activity is frozen per transaction: ask outside the holder's.
      const [row] = await sql(`select count(*)::int as n from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'`);
      waiting = row!.n as number;
    }
    await holder.query('commit');
    return await both;
  } finally {
    await holder.end();
  }
}

const splitBody = (a: { id: string }, b: { id: string }, clientId: string) => ({
  paise: 1000,
  payerUserId: a.id,
  shares: [
    { userId: a.id, paise: 500 },
    { userId: b.id, paise: 500 },
  ],
  clientId,
});
const settleBody = (b: { id: string }, clientId: string) => ({ withUserId: b.id, paise: 700, direction: 'paid', note: 'cash', clientId });

const count = async (table: string, column: string, userId: string) =>
  (await sql(`select count(*)::int as n from ${table} where ${column} = ?`, [userId]))[0]!.n;

describe.each([
  { kind: 'split', path: '/v1/splits', table: 'splits', creator: 'created_by_id', body: splitBody },
  { kind: 'settlement', path: '/v1/settlements', table: 'settlements', creator: 'user_id', body: (_a: { id: string }, b: { id: string }, id: string) => settleBody(b, id) },
])('a $kind sent again with the same clientId', ({ path, table, creator, body }) => {
  it('answers with the first one and neither saves nor notifies again', async () => {
    const [a, b] = await pair();
    const sent = body(a, b, crypto.randomUUID());
    jobs.length = 0;
    const first = await post(path, a.id, sent);
    const again = await post(path, a.id, sent);
    expect([first.status, again.status]).toEqual([201, 201]);
    expect(again.body).toEqual(first.body);
    expect(await count(table, creator, a.id)).toBe(1);
    expect(jobs).toHaveLength(1);
  });

  it('saves and notifies once when two requests race', async () => {
    const [a, b] = await pair();
    const sent = body(a, b, crypto.randomUUID());
    jobs.length = 0;
    const [one, two] = await race(table, () => post(path, a.id, sent));
    expect([one.status, two.status]).toEqual([201, 201]);
    expect(two.body.id).toBe(one.body.id);
    expect(await count(table, creator, a.id)).toBe(1);
    expect(jobs).toHaveLength(1);
  });

  it('refuses changed content instead of answering with the old one', async () => {
    const [a, b] = await pair();
    const sent = body(a, b, crypto.randomUUID());
    await post(path, a.id, sent);
    const changed = await post(path, a.id, { ...sent, note: 'changed' });
    expect([changed.status, changed.body.error]).toEqual([409, 'client_id_reused']);
    expect(await count(table, creator, a.id)).toBe(1);
  });

  it('names the saved settle-up to its creator only, when the content changed', async () => {
    const [a, b] = await pair();
    const sent = body(a, b, crypto.randomUUID());
    const first = await post(path, a.id, sent);
    const changed = await post(path, a.id, { ...sent, note: 'changed' });
    expect(changed.body.settlementId).toBe(table === 'settlements' ? first.body.id : undefined);
    // The same id from someone else is theirs: saved, nothing of the other's said.
    const theirs = await post(path, b.id, table === 'settlements' ? { ...sent, withUserId: a.id, direction: 'received' } : sent);
    expect(theirs.body.settlementId).toBeUndefined();
  });

  it("keeps clientIds per creator: another user's row is never answered", async () => {
    const [a, b] = await pair();
    const [c, d] = await pair();
    const clientId = crypto.randomUUID();
    const mine = await post(path, a.id, body(a, b, clientId));
    const theirs = await post(path, c.id, body(c, d, clientId));
    expect(theirs.status).toBe(201);
    expect(theirs.body.id).not.toBe(mine.body.id);
  });
});

describe('a split repeat and the free daily limit', () => {
  it('still answers the saved split when a new one would need a countdown; a new one does', async () => {
    const [a, b] = await pair();
    await post('/v1/splits', a.id, splitBody(a, b, crypto.randomUUID()));
    await post('/v1/splits', a.id, splitBody(a, b, crypto.randomUUID()));
    const third = splitBody(a, b, crypto.randomUUID());
    const first = await post('/v1/splits', a.id, third);
    const again = await post('/v1/splits', a.id, third);
    expect([again.status, again.body.id]).toEqual([201, first.body.id]);
    const fourth = await post('/v1/splits', a.id, splitBody(a, b, crypto.randomUUID()));
    expect(fourth.body.error).toBe('countdown_required');
  });
});

describe('POST /v1/groups with a clientId', () => {
  const groupsOf = async (userId: string) => (await sql('select id from groups where created_by_id = ?', [userId])).length;

  it('answers a repeat with the first group, and another form makes its own', async () => {
    const [a, b] = await pair();
    const body = { name: 'Flat', memberUserIds: [b.id], clientId: crypto.randomUUID() };
    const first = await post('/v1/groups', a.id, body);
    const again = await post('/v1/groups', a.id, body);
    expect([first.status, again.status]).toEqual([201, 201]);
    expect(again.body).toEqual(first.body);
    expect(await groupsOf(a.id)).toBe(1);
    expect(await sql('select id from group_member_invites where inviter_id = ?', [a.id])).toHaveLength(1);
    await post('/v1/groups', a.id, { ...body, clientId: crypto.randomUUID() });
    expect(await groupsOf(a.id)).toBe(2);
    // The id is the creator's own: another user's is a new group.
    expect((await post('/v1/groups', b.id, { ...body, memberUserIds: [] })).body.id).not.toBe(first.body.id);
  });

  it('saves one group when two tries race', async () => {
    const [a, b] = await pair();
    const body = { name: 'Trip', memberUserIds: [b.id], clientId: crypto.randomUUID() };
    const [x, y] = await race('groups', () => post('/v1/groups', a.id, body));
    expect([x.status, y.status]).toEqual([201, 201]);
    expect(x.body.id).toBe(y.body.id);
    expect(await groupsOf(a.id)).toBe(1);
  });

  it('does not hand back a group deleted since', async () => {
    const [a] = await pair();
    const body = { name: 'Gone', memberUserIds: [], clientId: crypto.randomUUID() };
    const { id } = (await post('/v1/groups', a.id, body)).body as { id: string };
    await sql('update groups set deleted_at = now() where id = ?', [id]);
    expect((await post('/v1/groups', a.id, body)).status).toBe(404);
  });

  it('passes on a failure that is not a repeat', async () => {
    const [a] = await pair();
    const body = { name: 'No photo', memberUserIds: [], photoFileId: crypto.randomUUID(), clientId: crypto.randomUUID() };
    expect((await post('/v1/groups', a.id, body)).status).toBe(400);
    expect(await groupsOf(a.id)).toBe(0);
  });
});

import type { PgBoss } from 'pg-boss';
import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { createApp } from '../../../src/app.js';
import { startJobs } from '../../../src/jobs/boss.js';
import {
  DELETION_QUEUE,
  registerDeletionJobs,
  runDeletionJob,
  type DeletionEnqueue,
} from '../../../src/modules/auth/deletion-jobs.js';
import { StoreError } from '../../../src/modules/billing/store.js';
import { UserSchema } from '../../../src/modules/users/user.entity.js';
import { FakeApple, FakePlay } from '../../support/billing.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';
import { fakeDeps, fbToken } from './fakes.js';

/** Firebase and Play at the interface edge: each can be taken down. */
const play = new FakePlay();
const deleted: string[] = [];
let firebaseDown = false;
const firebase = {
  ...fakeDeps().firebase,
  deleteUser: async (uid: string) => {
    if (firebaseDown) throw new Error(`no network for ${uid}`);
    deleted.push(uid);
  },
};

let db: TestDb;
let boss: PgBoss;
let enqueue: DeletionEnqueue;
let failAfterEnqueue = false;
let app: ReturnType<typeof createApp>;
let n = 0;
const em = () => db.orm.em.fork();
const jobs = async () =>
  (await em().execute('select state, data, retry_limit, output from pgboss.job where name = ?', [DELETION_QUEUE])) as {
    state: string;
    data: Record<string, string>;
    retry_limit: number;
    output: unknown;
  }[];
const drained = () => vi.waitFor(async () => expect(await jobs()).toEqual([]), { timeout: 15_000, interval: 200 });

beforeAll(async () => {
  db = await testDb();
  boss = await startJobs(db.config);
  enqueue = await registerDeletionJobs(boss, db.orm, { play, firebase });
  app = createApp({
    orm: db.orm,
    config: db.config,
    deps: {
      auth: fakeDeps({ firebase }),
      billing: { verifiers: { play, apple: new FakeApple(), oidc: async () => ({ email: null, emailVerified: false }) } },
      deletionQueue: async (tem, userId, uids) => {
        await enqueue(tem, userId, uids);
        if (failAfterEnqueue) throw new Error('crash before commit');
      },
    },
  });
});
afterAll(async () => {
  await boss.stop();
  await app.locals.close();
  await db.close();
});
beforeEach(() => {
  deleted.length = 0;
  play.cancelled.length = 0;
});

async function account() {
  const identity = { uid: `del-${++n}`, phoneNumber: `+9166${String(n).padStart(8, '0')}` };
  const res = await request(app)
    .post('/v1/auth/firebase')
    .send({ idToken: fbToken(identity), deviceId: `ddev-${n}`, devicePlatform: 'android' });
  const id = res.body.user.id as string;
  const token = `play-${n}`;
  await em().execute(
    `insert into store_purchases (id, created_at, updated_at, user_id, platform, store_purchase_id, product_id, state, environment)
     values (gen_random_uuid(), now(), now(), ?, 'google', ?, 'premium_monthly', 'active', 'production')`,
    [id, token],
  );
  const remove = () =>
    request(app)
      .delete('/v1/me')
      .set({ Authorization: `Bearer ${res.body.accessToken}` })
      .send({ recentIdToken: fbToken({ ...identity, authAgeSec: 30 }) });
  return { id, uid: identity.uid, token, remove };
}

describe('account deletion follow-ups', () => {
  it('cancels Play and deletes the Firebase user from jobs, then removes their data', async () => {
    const a = await account();
    expect((await a.remove()).status).toBe(204);
    await drained();
    expect(play.cancelled).toEqual([a.token]);
    expect(deleted).toEqual([a.uid]);
  });

  it('keeps and retries both while the providers are down, logging code words only', async () => {
    const error = vi.spyOn(console, 'error').mockImplementation(() => {});
    firebaseDown = true;
    play.cancelFails = true;
    const a = await account();
    expect((await a.remove()).status).toBe(204);
    await vi.waitFor(async () => expect((await jobs()).map((j) => j.state)).toEqual(['retry', 'retry']), {
      timeout: 15_000,
      interval: 200,
    });
    const waiting = await jobs();
    expect(waiting.map((j) => j.data)).toEqual(expect.arrayContaining([{ userId: a.id }, { firebaseUid: a.uid }]));
    expect(waiting.every((j) => j.retry_limit >= 60)).toBe(true);
    expect(JSON.stringify(waiting.map((j) => j.output))).not.toContain(a.uid);
    expect(error).toHaveBeenCalledWith('play_cancel_failed', { platform: 'google' });
    expect(error).toHaveBeenCalledWith('firebase_delete_failed');
    expect(JSON.stringify(error.mock.calls)).not.toContain(a.uid);

    firebaseDown = false;
    play.cancelFails = false;
    await em().execute('update pgboss.job set start_after = now() where name = ?', [DELETION_QUEUE]);
    await drained();
    expect(play.cancelled).toEqual([a.token]);
    expect(deleted).toEqual([a.uid]);
    error.mockRestore();
  });

  it('raises one line when a follow-up has used its last retry (#97)', async () => {
    const error = vi.spyOn(console, 'error').mockImplementation(() => {});
    firebaseDown = true;
    play.cancelFails = true;
    const a = await account();
    expect((await a.remove()).status).toBe(204);
    const states = async (wanted: string[]) =>
      vi.waitFor(async () => expect((await jobs()).map((j) => j.state)).toEqual(wanted), { timeout: 15_000, interval: 200 });
    await states(['retry', 'retry']);
    expect(error).not.toHaveBeenCalledWith('account_deletion_followup_failed', expect.anything());
    await em().execute('update pgboss.job set retry_count = retry_limit - 1, start_after = now() where name = ?', [DELETION_QUEUE]);
    await states(['failed', 'failed']);
    expect(error).toHaveBeenCalledWith('account_deletion_followup_failed', { followUp: 'play_cancel' });
    expect(error).toHaveBeenCalledWith('account_deletion_followup_failed', { followUp: 'firebase_delete' });
    expect(JSON.stringify(error.mock.calls)).not.toContain(a.uid);
    expect(JSON.stringify(error.mock.calls)).not.toContain(a.id);
    await em().execute('delete from pgboss.job where name = ?', [DELETION_QUEUE]);
    firebaseDown = false;
    play.cancelFails = false;
    error.mockRestore();
  });

  it('commits the jobs with the deletion or not at all', async () => {
    const a = await account();
    failAfterEnqueue = true;
    expect((await a.remove()).status).toBe(500);
    failAfterEnqueue = false;
    expect(await jobs()).toEqual([]);
    expect((await em().findOneOrFail(UserSchema, { id: a.id })).deletedAt).toBeNull();
  });
});

describe('runDeletionJob', () => {
  const run = (job: Parameters<typeof runDeletionJob>[2], deps = {}) =>
    runDeletionJob(em(), { play, firebase, ...deps }, job);

  it('leaves a Firebase user that has opened a new account since', async () => {
    const u = await createUser(em(), { firebaseUid: 'back-again' });
    await run({ firebaseUid: u.firebaseUid! });
    expect(deleted).toEqual([]);
  });

  it('treats an already deleted Firebase user and a token Google rejects as done', async () => {
    const error = vi.spyOn(console, 'error').mockImplementation(() => {});
    const gone = async () => {
      throw Object.assign(new Error('x'), { code: 'auth/user-not-found' });
    };
    await expect(run({ firebaseUid: 'gone' }, { firebase: { ...firebase, deleteUser: gone } })).resolves.toBeUndefined();
    const a = await account();
    const rejected = async () => {
      throw new StoreError('invalid');
    };
    await expect(run({ userId: a.id }, { play: { cancelSubscription: rejected } })).resolves.toBeUndefined();
    error.mockRestore();
  });
});

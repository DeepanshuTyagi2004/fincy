import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { startJobs } from '../../src/jobs/boss.js';
import { emptyDb, type EmptyDb } from '../support/db.js';

let db: EmptyDb;
beforeAll(async () => {
  db = await emptyDb();
});
afterAll(() => db.drop());

describe('startJobs', () => {
  it('boots pg-boss, creates queues and runs a job', async () => {
    const boss = await startJobs(db.config);
    try {
      const done = new Promise<unknown>((resolve) => {
        void boss.work('a1-smoke', async ([job]) => resolve(job?.data));
      });
      await boss.createQueue('a1-smoke');
      await boss.send('a1-smoke', { hello: 'world' });
      expect(await done).toEqual({ hello: 'world' });
    } finally {
      await boss.stop({ graceful: false });
    }
  });
});

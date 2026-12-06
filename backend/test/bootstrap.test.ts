import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createServer } from 'node:net';
import request from 'supertest';
import { startServer } from '../src/bootstrap.js';
import { RECONCILE_CRON, RECONCILE_QUEUE } from '../src/modules/billing/jobs.js';
import { emptyDb, type EmptyDb } from './support/db.js';

let db: EmptyDb;
beforeAll(async () => {
  db = await emptyDb();
});
afterAll(() => db.drop());

describe('startServer', () => {
  it('migrates, serves requests and shuts down cleanly', async () => {
    const running = await startServer({ ...db.config, PORT: 0 });
    try {
      const res = await request(running.server).get('/v1/health/ready');
      expect(res.status).toBe(200);
      // Above a load balancer's 60 s idle timeout.
      expect(running.server.keepAliveTimeout).toBeGreaterThan(60_000);
      expect(running.server.headersTimeout).toBeGreaterThan(running.server.keepAliveTimeout);
      expect(await running.orm.migrator.getPending()).toHaveLength(0);
      // Daily billing reconcile is scheduled by bootstrap.
      const schedules = await running.orm.em.fork().execute('select name, cron from pgboss.schedule');
      expect(schedules).toEqual([{ name: RECONCILE_QUEUE, cron: RECONCILE_CRON }]);
    } finally {
      await running.stop();
    }
  });

  it('cleans up and rejects when listening fails', async () => {
    const blocker = createServer();
    await new Promise<void>((r) => blocker.listen(0, r));
    const port = (blocker.address() as { port: number }).port;
    try {
      await expect(startServer({ ...db.config, PORT: port })).rejects.toThrow();
    } finally {
      blocker.close();
    }
  });
});

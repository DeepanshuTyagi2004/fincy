import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import request from 'supertest';
import { startServer } from '../src/bootstrap.js';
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
      expect(await running.orm.migrator.getPending()).toHaveLength(0);
    } finally {
      await running.stop();
    }
  });
});

import express from 'express';
import pg from 'pg';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { createApp } from '../../src/app.js';
import { correlationId } from '../../src/http/correlation.js';
import { errorHandler } from '../../src/http/errors.js';
import { rateLimit } from '../../src/http/rate-limit.js';
import { testDb, type TestDb } from '../support/db.js';

let db: TestDb;
let pool: pg.Pool;
beforeAll(async () => {
  db = await testDb();
  pool = new pg.Pool({ connectionString: db.url });
});
afterAll(async () => {
  await pool.end();
  await db.close();
});

function appWith(limiter: express.RequestHandler, usePool: pg.Pool = pool) {
  const app = express();
  app.locals.pool = usePool;
  app.use(correlationId);
  app.get('/x', limiter, (_req, res) => res.json({ ok: true }));
  app.use(errorHandler);
  return app;
}

describe('rateLimit', () => {
  it('returns 429 after N requests, with Retry-After', async () => {
    const app = appWith(rateLimit('t1', 3, 60));
    for (let i = 0; i < 3; i++) {
      expect((await request(app).get('/x')).status).toBe(200);
    }
    const res = await request(app).get('/x');
    expect(res.status).toBe(429);
    expect(res.body.error).toBe('rate_limited');
    expect(res.body.correlationId).toBe(res.headers['x-correlation-id']);
    expect(Number(res.headers['retry-after'])).toBeGreaterThan(0);
  });

  it('counts per key function value', async () => {
    const app = appWith(rateLimit('t2', 1, 60, (req) => String(req.header('x-k'))));
    expect((await request(app).get('/x').set('x-k', 'a')).status).toBe(200);
    expect((await request(app).get('/x').set('x-k', 'b')).status).toBe(200);
    expect((await request(app).get('/x').set('x-k', 'a')).status).toBe(429);
  });

  it('defaults to counting per client IP', async () => {
    const app = appWith(rateLimit('t3', 1, 60));
    expect((await request(app).get('/x')).status).toBe(200);
    expect((await request(app).get('/x')).status).toBe(429);
  });

  it('falls back to a shared key when the IP is unknown', async () => {
    const limiter = rateLimit('t4', 1, 60);
    const req = { ip: undefined, app: { locals: { pool } } } as unknown as express.Request;
    const res = { setHeader: () => undefined } as unknown as express.Response;
    await new Promise<void>((resolve) => limiter(req, res, () => resolve()));
    const errors: unknown[] = [];
    await new Promise<void>((resolve) =>
      limiter(req, res, (e) => {
        errors.push(e);
        resolve();
      }),
    );
    expect(errors[0]).toMatchObject({ status: 429 });
  });

  it('shares one count between two separate limiter instances (two processes)', async () => {
    const poolB = new pg.Pool({ connectionString: db.url });
    try {
      const a = appWith(rateLimit('shared', 2, 60));
      const b = appWith(rateLimit('shared', 2, 60), poolB);
      expect((await request(a).get('/x')).status).toBe(200);
      expect((await request(b).get('/x')).status).toBe(200);
      expect((await request(a).get('/x')).status).toBe(429);
      expect((await request(b).get('/x')).status).toBe(429);
    } finally {
      await poolB.end();
    }
  });

  it('fails closed with 500 (not allow) when the database is unavailable', async () => {
    const dead = new pg.Pool({ connectionString: db.url });
    await dead.end();
    const res = await request(appWith(rateLimit('t5', 1, 60), dead)).get('/x');
    expect(res.status).toBe(500);
  });
});

describe('createApp pool', () => {
  it('exposes a pool on app.locals and a close hook', async () => {
    const app = createApp({ orm: db.orm, config: db.config });
    expect(app.locals.pool).toBeInstanceOf(pg.Pool);
    await app.locals.close();
  });

  it('survives PostgreSQL dropping an idle connection, logging only the error name', async () => {
    const app = createApp({ orm: db.orm, config: db.config });
    const log = vi.spyOn(console, 'error').mockImplementation(() => {});
    try {
      const appPool: pg.Pool = app.locals.pool;
      const { rows } = await appPool.query('select pg_backend_pid() as pid');
      // What a PostgreSQL restart does to every idle client.
      const dropped = new Promise<void>((resolve) => appPool.once('remove', () => resolve()));
      await pool.query('select pg_terminate_backend($1)', [rows[0].pid]);
      await dropped;
      expect(log.mock.calls).toEqual([['rate_limit_pool_error', { name: 'error' }]]);
      expect((await appPool.query('select 1 as ok')).rows[0].ok).toBe(1);
    } finally {
      log.mockRestore();
      await app.locals.close();
    }
  });
});

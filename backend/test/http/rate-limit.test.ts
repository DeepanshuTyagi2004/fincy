import express from 'express';
import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { correlationId } from '../../src/http/correlation.js';
import { errorHandler } from '../../src/http/errors.js';
import { rateLimit } from '../../src/http/rate-limit.js';

function appWith(limiter: express.RequestHandler) {
  const app = express();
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
    const limiter = rateLimit('t2', 1, 60, (req) => String(req.header('x-k')));
    const app = appWith(limiter);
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
    const req = { ip: undefined } as unknown as express.Request;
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
});

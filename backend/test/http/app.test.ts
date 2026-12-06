import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { testApp, type TestApp } from '../support/app.js';

let t: TestApp;
beforeAll(async () => {
  t = await testApp();
});
afterAll(() => t.close());

describe('app', () => {
  it('GET /v1/health returns ok with a correlation id header', async () => {
    const res = await request(t.app).get('/v1/health');
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ status: 'ok' });
    expect(res.headers['x-correlation-id']).toMatch(/^[0-9a-f-]{36}$/);
  });

  it('GET /health stays available for load balancers', async () => {
    const res = await request(t.app).get('/health');
    expect(res.status).toBe(200);
  });

  it('GET /v1/health/ready checks the database', async () => {
    const res = await request(t.app).get('/v1/health/ready');
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ status: 'ok' });
  });

  it('GET /health/ready is not served at the top level (it needs the database context)', async () => {
    expect((await request(t.app).get('/health')).status).toBe(200);
    expect((await request(t.app).get('/health/ready')).status).toBe(404);
  });

  it('echoes a well-formed incoming correlation id', async () => {
    const res = await request(t.app).get('/v1/health').set('X-Correlation-Id', 'abc-12345678');
    expect(res.headers['x-correlation-id']).toBe('abc-12345678');
  });

  it('replaces a malformed incoming correlation id', async () => {
    const res = await request(t.app).get('/v1/health').set('X-Correlation-Id', 'bad id <script>');
    expect(res.headers['x-correlation-id']).toMatch(/^[0-9a-f-]{36}$/);
  });

  it('unknown route returns 404 json with correlation id', async () => {
    const res = await request(t.app).get('/nope');
    expect(res.status).toBe(404);
    expect(res.body.error).toBe('not_found');
    expect(res.body.correlationId).toBe(res.headers['x-correlation-id']);
  });

  it('malformed JSON does not echo the request body', async () => {
    const secret = 'Rs 1234 debited from A/c XX9876';
    const res = await request(t.app)
      .post('/v1/health')
      .set('Content-Type', 'application/json')
      .send(`{"sms": "${secret}"`);
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('bad_request');
    expect(JSON.stringify(res.body)).not.toContain('1234');
  });

  it('rejects a body over 100 KB', async () => {
    const res = await request(t.app)
      .post('/v1/health')
      .set('Content-Type', 'application/json')
      .send(JSON.stringify({ pad: 'x'.repeat(101 * 1024) }));
    expect(res.status).toBe(413);
    expect(res.body.error).toBe('payload_too_large');
  });
});

describe('readiness failure', () => {
  it('returns 503 when the database does not answer', async () => {
    const { createApp } = await import('../../src/app.js');
    const orm = {
      em: { fork: () => ({ getConnection: () => ({ execute: () => Promise.reject(new Error('down')) }) }) },
    } as unknown as typeof t.db.orm;
    const res = await request(createApp({ orm, config: t.db.config })).get('/v1/health/ready');
    expect(res.status).toBe(503);
    expect(res.body.error).toBe('unavailable');
  });
});

describe('request scoped entity manager', () => {
  it('gives each request its own fork', async () => {
    const { createApp } = await import('../../src/app.js');
    const { Router } = await import('express');
    const seen: unknown[] = [];
    const probe = Router();
    probe.get('/probe', (req, res) => {
      seen.push(req.em);
      res.json({});
    });
    const app = createApp({ orm: t.db.orm, config: t.db.config, extraRoutes: probe });
    await request(app).get('/v1/probe');
    await request(app).get('/v1/probe');
    expect(seen[0]).not.toBe(seen[1]);
    expect(seen[0]).not.toBe(t.db.orm.em);
  });
});

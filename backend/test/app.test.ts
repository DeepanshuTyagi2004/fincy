import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { createApp } from '../src/app.js';
import { loadConfig } from '../src/config.js';

describe('app', () => {
  const app = createApp();

  it('GET /health returns ok', async () => {
    const res = await request(app).get('/health');
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ status: 'ok' });
  });

  it('unknown route returns 404 json', async () => {
    const res = await request(app).get('/nope');
    expect(res.status).toBe(404);
    expect(res.body).toEqual({ error: 'not_found' });
  });

  it('malformed JSON does not echo the request body', async () => {
    const secret = 'Rs 1234 debited from A/c XX9876';
    const res = await request(app)
      .post('/health')
      .set('Content-Type', 'application/json')
      .send(`{"sms": "${secret}"`);
    expect(res.status).toBe(400);
    expect(JSON.stringify(res.body)).not.toContain('1234');
  });
});

describe('loadConfig', () => {
  it('applies defaults', () => {
    expect(loadConfig({})).toEqual({ NODE_ENV: 'development', PORT: 3000 });
  });

  it('rejects an invalid port without printing its value', () => {
    expect(() => loadConfig({ PORT: 'secret-value' })).toThrow(/^Invalid environment variables: PORT$/);
  });
});

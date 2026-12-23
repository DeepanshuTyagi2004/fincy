import express from 'express';
import request from 'supertest';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { HttpError, errorHandler } from '../../src/http/errors.js';
import { correlationId } from '../../src/http/correlation.js';

function appThrowing(err: unknown) {
  const app = express();
  app.use(correlationId);
  app.get('/x', () => {
    throw err;
  });
  app.use(errorHandler);
  return app;
}

afterEach(() => vi.restoreAllMocks());

describe('errorHandler', () => {
  it('maps HttpError to its status and code', async () => {
    const res = await request(appThrowing(new HttpError(402, 'split_limit', { splitsToday: 6 }))).get('/x');
    expect(res.status).toBe(402);
    expect(res.body).toMatchObject({ error: 'split_limit', splitsToday: 6 });
    expect(res.body.correlationId).toBe(res.headers['x-correlation-id']);
  });

  it('maps HttpError without extra fields', async () => {
    const res = await request(appThrowing(new HttpError(403, 'forbidden'))).get('/x');
    expect(res.body).toEqual({ error: 'forbidden', correlationId: res.headers['x-correlation-id'] });
  });

  it('maps unknown errors to a generic 500 and logs only the name', async () => {
    const log = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const res = await request(appThrowing(new Error('secret purchase token abc'))).get('/x');
    expect(res.status).toBe(500);
    expect(res.body.error).toBe('internal_error');
    expect(JSON.stringify(res.body)).not.toContain('secret');
    expect(JSON.stringify(log.mock.calls)).not.toContain('secret');
    expect(JSON.stringify(log.mock.calls)).toContain(res.headers['x-correlation-id']);
  });

  it('logs the database error code (SQLSTATE) when there is one, never the message', async () => {
    const log = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const err = Object.assign(new Error('deadlock detected for user abc'), { code: '40P01' });
    const res = await request(appThrowing(err)).get('/x');
    expect(res.status).toBe(500);
    expect(log).toHaveBeenCalledWith('unhandled_error', expect.objectContaining({ code: '40P01' }));
    // A word no random correlation id can hold.
    expect(JSON.stringify(log.mock.calls)).not.toContain('deadlock detected');
  });

  it('survives a thrown non-error value', async () => {
    vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const res = await request(appThrowing('boom')).get('/x');
    expect(res.status).toBe(500);
  });

  it('keeps an out-of-range err.status as 500', async () => {
    vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const res = await request(appThrowing({ status: 700 })).get('/x');
    expect(res.status).toBe(500);
  });
});

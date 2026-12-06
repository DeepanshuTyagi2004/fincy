import type { Request, RequestHandler } from 'express';
import type pg from 'pg';
import { RateLimiterPostgres, RateLimiterRes } from 'rate-limiter-flexible';
import { HttpError } from './errors.js';

const byIp = (req: Request) => req.ip ?? 'unknown';

/**
 * Fixed-window limiter: `points` requests per `durationSec` per key, then 429
 * with `Retry-After`. `name` separates buckets; `keyOf` defaults to client IP
 * (behind a load balancer, set `TRUST_PROXY_HOPS`, or every client shares one
 * IP). Counts live in the `rate_limits` table (created by a migration), so
 * they are shared by all instances and survive restarts. If the database
 * fails the request fails (500): the limiter never fails open.
 */
export function rateLimit(
  name: string,
  points: number,
  durationSec: number,
  keyOf: (req: Request) => string = byIp,
): RequestHandler {
  // One limiter per pool; the pool comes from the app (`app.locals.pool`).
  const limiters = new WeakMap<pg.Pool, RateLimiterPostgres>();
  return async (req, res, next) => {
    const pool: pg.Pool = req.app.locals.pool;
    let limiter = limiters.get(pool);
    if (limiter === undefined) {
      limiter = new RateLimiterPostgres({
        storeClient: pool,
        storeType: 'pool',
        tableName: 'rate_limits',
        tableCreated: true,
        keyPrefix: name,
        points,
        duration: durationSec,
        clearExpiredByTimeout: true,
      });
      limiters.set(pool, limiter);
    }
    try {
      await limiter.consume(keyOf(req));
    } catch (rejected) {
      if (!(rejected instanceof RateLimiterRes)) throw rejected;
      res.setHeader('Retry-After', String(Math.max(1, Math.ceil(rejected.msBeforeNext / 1000))));
      next(new HttpError(429, 'rate_limited'));
      return;
    }
    next();
  };
}

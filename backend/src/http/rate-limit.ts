import type { Request, RequestHandler } from 'express';
import { RateLimiterMemory, RateLimiterRes } from 'rate-limiter-flexible';
import { HttpError } from './errors.js';

const byIp = (req: Request) => req.ip ?? 'unknown';

/**
 * Fixed-window limiter: `points` requests per `durationSec` per key, then 429
 * with `Retry-After`. `name` separates buckets; `keyOf` defaults to client IP
 * (behind a proxy, set `TRUST_PROXY_HOPS`). In-memory: counts are per process.
 */
export function rateLimit(
  name: string,
  points: number,
  durationSec: number,
  keyOf: (req: Request) => string = byIp,
): RequestHandler {
  const limiter = new RateLimiterMemory({ keyPrefix: name, points, duration: durationSec });
  return async (req, res, next) => {
    try {
      await limiter.consume(keyOf(req));
    } catch (rejected) {
      /* v8 ignore next -- consume() only rejects with RateLimiterRes for the memory store */
      if (!(rejected instanceof RateLimiterRes)) throw rejected;
      res.setHeader('Retry-After', String(Math.max(1, Math.ceil(rejected.msBeforeNext / 1000))));
      next(new HttpError(429, 'rate_limited'));
      return;
    }
    next();
  };
}

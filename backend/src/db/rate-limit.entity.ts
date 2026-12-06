import { defineEntity, p } from '@mikro-orm/core';

/**
 * Counters for rate-limiter-flexible's RateLimiterPostgres. The library reads
 * and writes this table with raw SQL; the entity exists so the schema is
 * owned by a migration and covered by the drift guard test.
 */
export const RateLimitSchema = defineEntity({
  name: 'RateLimit',
  tableName: 'rate_limits',
  properties: {
    key: p.string().primary(),
    points: p.integer().default(0),
    expire: p.bigint().nullable(),
  },
});

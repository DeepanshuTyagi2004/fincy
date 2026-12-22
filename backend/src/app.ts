import express, { type Router } from 'express';
import pg from 'pg';
import helmet from 'helmet';
import type { Config } from './config.js';
import type { Orm } from './db/orm.js';
import { correlationId } from './http/correlation.js';
import { errorHandler, notFound } from './http/errors.js';
import { v1Router, type V1Deps } from './http/v1.js';
import { livenessRouter } from './modules/health/health.routes.js';

export interface AppDeps {
  orm: Orm;
  config: Config;
  /** Extra routes mounted under `/v1` (used by tests and feature tasks). */
  extraRoutes?: Router;
  /** Injected services and ports for feature modules (see `V1Deps`). */
  deps?: V1Deps;
}

export function createApp({ orm, config, extraRoutes, deps }: AppDeps) {
  const app = express();
  app.locals.config = config;
  // Used by the rate limiter (shared counters in Postgres). Small: it only does upserts.
  const pool = new pg.Pool({ connectionString: config.DATABASE_URL, max: 3 });
  // An idle client can fail (PostgreSQL restart). Without a listener that crashes the process.
  pool.on('error', (err) => console.error('rate_limit_pool_error', { name: err.name }));
  app.locals.pool = pool;
  /** Releases the rate-limit pool. Call on shutdown. */
  app.locals.close = () => pool.end();

  app.disable('x-powered-by');
  app.set('trust proxy', config.TRUST_PROXY_HOPS);
  app.use(correlationId);
  app.use(helmet());
  app.use(express.json({ limit: '100kb' }));

  // Load balancer liveness, no database.
  app.use('/health', livenessRouter);
  app.use('/v1', v1Router(orm, config, extraRoutes, deps));

  app.use(notFound);
  app.use(errorHandler);
  return app;
}

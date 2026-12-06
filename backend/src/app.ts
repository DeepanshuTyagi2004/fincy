import express, { type Router } from 'express';
import pg from 'pg';
import helmet from 'helmet';
import type { Config } from './config.js';
import type { Orm } from './db/orm.js';
import { correlationId } from './http/correlation.js';
import { errorHandler, notFound } from './http/errors.js';
import { v1Router, type FeatureDeps } from './http/v1.js';
import { healthRouter } from './modules/health/health.routes.js';

export interface AppDeps {
  orm: Orm;
  config: Config;
  /** Extra routes mounted under `/v1` (used by tests and feature tasks). */
  extraRoutes?: Router;
  /** Ports injected into feature routers (entitlements, clock). */
  features?: FeatureDeps;
}

export function createApp({ orm, config, extraRoutes, features }: AppDeps) {
  const app = express();
  app.locals.config = config;
  // Used by the rate limiter (shared counters in Postgres). Small: it only does upserts.
  const pool = new pg.Pool({ connectionString: config.DATABASE_URL, max: 3 });
  app.locals.pool = pool;
  /** Releases the rate-limit pool. Call on shutdown. */
  app.locals.close = () => pool.end();

  app.disable('x-powered-by');
  app.set('trust proxy', config.TRUST_PROXY_HOPS);
  app.use(correlationId);
  app.use(helmet());
  app.use(express.json({ limit: '100kb' }));

  // Load balancer liveness, no database.
  app.use('/health', healthRouter);
  app.use('/v1', v1Router(orm, config, extraRoutes, features));

  app.use(notFound);
  app.use(errorHandler);
  return app;
}

import express, { type Router } from 'express';
import helmet from 'helmet';
import type { Config } from './config.js';
import type { Orm } from './db/orm.js';
import { correlationId } from './http/correlation.js';
import { errorHandler, notFound } from './http/errors.js';
import { v1Router } from './http/v1.js';
import { healthRouter } from './modules/health/health.routes.js';

export interface AppDeps {
  orm: Orm;
  config: Config;
  /** Extra routes mounted under `/v1` (used by tests and feature tasks). */
  extraRoutes?: Router;
}

export function createApp({ orm, config, extraRoutes }: AppDeps) {
  const app = express();
  app.locals.config = config;

  app.disable('x-powered-by');
  app.set('trust proxy', config.TRUST_PROXY_HOPS);
  app.use(correlationId);
  app.use(helmet());
  app.use(express.json({ limit: '100kb' }));

  // Load balancer liveness, no database.
  app.use('/health', healthRouter);
  app.use('/v1', v1Router(orm, config, extraRoutes));

  app.use(notFound);
  app.use(errorHandler);
  return app;
}

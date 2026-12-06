import { Router } from 'express';
import type { Config } from '../config.js';
import type { Orm } from '../db/orm.js';
import { billingRouter, type BillingDeps } from '../modules/billing/billing.routes.js';
import { createStoreVerifiers } from '../modules/billing/adapters/index.js';
import { healthRouter } from '../modules/health/health.routes.js';

/**
 * All `/v1` routes. Feature routers (auth, purchases, ...) are mounted here
 * by later tasks. Every request gets its own entity manager fork.
 */
/** Injected services; each key is optional and defaults to the real implementation. */
export interface V1Deps {
  billing?: Partial<BillingDeps>;
}

export function v1Router(orm: Orm, config: Config, extraRoutes?: Router, deps: V1Deps = {}): Router {
  const router = Router();
  router.use((req, _res, next) => {
    req.em = orm.em.fork();
    next();
  });
  router.use('/health', healthRouter);
  router.use(billingRouter(config, { ...deps.billing, verifiers: deps.billing?.verifiers ?? createStoreVerifiers(config) }));
  if (extraRoutes !== undefined) router.use(extraRoutes);
  return router;
}

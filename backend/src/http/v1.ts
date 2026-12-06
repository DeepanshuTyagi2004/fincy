import { Router } from 'express';
import type { Config } from '../config.js';
import type { Orm } from '../db/orm.js';
import { splitsRouter, type SplitsDeps } from '../modules/splits/splits.routes.js';
import { healthRouter } from '../modules/health/health.routes.js';
import { registryRouter } from '../modules/registry/registry.routes.js';

/**
 * All `/v1` routes. Feature routers (auth, purchases, ...) are mounted here
 * by later tasks. Every request gets its own entity manager fork.
 */
/** Ports for feature routers; the controller wires real ones at integration. */
export interface FeatureDeps {
  splits?: SplitsDeps;
}

export function v1Router(orm: Orm, _config: Config, extraRoutes?: Router, features: FeatureDeps = {}): Router {
  const router = Router();
  router.use((req, _res, next) => {
    req.em = orm.em.fork();
    next();
  });
  router.use('/health', healthRouter);
  router.use('/registry', registryRouter());
  router.use(splitsRouter(features.splits));
  if (extraRoutes !== undefined) router.use(extraRoutes);
  return router;
}

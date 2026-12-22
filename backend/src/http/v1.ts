import { Router } from 'express';
import type { Config } from '../config.js';
import type { Orm } from '../db/orm.js';
import { splitsRouter, type SplitsDeps } from '../modules/splits/splits.routes.js';
import { authRouter, defaultAuthDeps, type AuthDeps } from '../modules/auth/auth.routes.js';
import type { DeletionEnqueue } from '../modules/auth/deletion-jobs.js';
import { billingRouter, type BillingDeps } from '../modules/billing/billing.routes.js';
import { createStoreVerifiers } from '../modules/billing/adapters/index.js';
import { healthRouter } from '../modules/health/health.routes.js';
import { cleanupDeletedAccount, referralOnNewUser } from '../modules/wiring.js';
import { bankRequestsRouter } from '../modules/bank-requests/bank-requests.routes.js';
import { createBlobStore } from '../modules/files/blob-factory.js';
import type { BlobStore } from '../modules/files/blob-store.js';
import { removeOwnedFiles } from '../modules/files/file-attach.js';
import { filesRouter } from '../modules/files/files.routes.js';
import { pushRouter } from '../modules/push/push.routes.js';
import { createInviteEvents, createSplitEvents, type PushEnqueue } from '../modules/push/push.service.js';
import { registryRouter } from '../modules/registry/registry.routes.js';

/**
 * All `/v1` routes. Feature routers (auth, purchases, ...) are mounted here
 * by later tasks. Every request gets its own entity manager fork.
 */
/** Injected services and ports per feature module (tests, or wiring real ports at integration). */
export interface V1Deps {
  auth?: Partial<AuthDeps>;
  splits?: SplitsDeps;
  billing?: Partial<BillingDeps>;
  /** Photo store; default is chosen from config (S3 when `BLOB_BUCKET` is set, else local disk). */
  files?: { blobs: BlobStore };
  /** Puts a `push.send` job on the queue (pg-boss from bootstrap). Without it nothing is pushed. */
  pushQueue?: PushEnqueue;
  /** Puts account-deletion follow-ups on the queue (pg-boss from bootstrap). Without it none are queued. */
  deletionQueue?: DeletionEnqueue;
}

export function v1Router(orm: Orm, config: Config, extraRoutes?: Router, deps: V1Deps = {}): Router {
  const router = Router();
  const verifiers = deps.billing?.verifiers ?? createStoreVerifiers(config);
  const blobs = deps.files?.blobs ?? createBlobStore(config);
  const enqueue: PushEnqueue = deps.pushQueue ?? (async () => undefined);
  router.use((req, _res, next) => {
    req.em = orm.em.fork();
    next();
  });
  router.use('/health', healthRouter);
  router.use(
    authRouter(config, {
      ...defaultAuthDeps(config),
      onNewUser: referralOnNewUser(config),
      onAccountDeleted: cleanupDeletedAccount,
      ...(deps.deletionQueue ? { enqueueDeletion: deps.deletionQueue } : {}),
      afterAccountDeleted: async (em, userId) => {
        await removeOwnedFiles(em, blobs, userId);
      },
      ...deps.auth,
    }),
  );
  router.use('/registry', registryRouter());
  router.use('/bank-requests', bankRequestsRouter());
  router.use(filesRouter(blobs));
  router.use('/me/push-token', pushRouter());
  router.use(
    splitsRouter({
      inviteEvents: createInviteEvents(() => orm.em.fork(), enqueue),
      splitEvents: createSplitEvents(enqueue),
      ...deps.splits,
      blobs,
    }),
  );
  router.use(billingRouter(config, { ...deps.billing, verifiers }));
  if (extraRoutes !== undefined) router.use(extraRoutes);
  return router;
}

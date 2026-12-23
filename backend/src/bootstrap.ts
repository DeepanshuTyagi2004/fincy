import type { Server } from 'node:http';
import { createApp } from './app.js';
import type { Config } from './config.js';
import { migrate } from './db/migrate.js';
import { createOrm, type Orm } from './db/orm.js';
import { startJobs } from './jobs/boss.js';
import { registerDeletionJobs } from './modules/auth/deletion-jobs.js';
import { createFirebaseVerifier } from './modules/auth/firebase.js';
import { createStoreVerifiers } from './modules/billing/adapters/index.js';
import { registerBillingJobs } from './modules/billing/jobs.js';
import { createBlobStore } from './modules/files/blob-factory.js';
import { registerFileJobs } from './modules/files/jobs.js';
import { createFirebasePush } from './modules/push/fcm-push.js';
import { registerPushJobs } from './modules/push/jobs.js';
import { createBillingService } from './modules/billing/service.js';

export interface RunningServer {
  server: Server;
  orm: Orm;
  stop(): Promise<void>;
}

/** Connects the database, applies pending migrations, starts jobs and HTTP. */
export async function startServer(config: Config): Promise<RunningServer> {
  // Undo list: if a later step fails, release what already started.
  const undo: Array<() => Promise<unknown>> = [];
  try {
    const orm = await createOrm(config);
    undo.push(() => orm.close(true));
    await migrate(orm);
    const boss = await startJobs(config);
    undo.push(() => boss.stop());
    const verifiers = createStoreVerifiers(config);
    const billing = createBillingService({ config, verifiers });
    await registerBillingJobs(boss, orm, billing.reconcile);
    const blobs = createBlobStore(config);
    await registerFileJobs(boss, orm, blobs);
    const pushQueue = await registerPushJobs(boss, orm, createFirebasePush(config));
    const deletionQueue = await registerDeletionJobs(boss, orm, { play: verifiers.play, firebase: createFirebaseVerifier(config) });
    const app = createApp({ orm, config, deps: { files: { blobs }, pushQueue, deletionQueue } });
    undo.push(() => app.locals.close());
    const server = app.listen(config.PORT);
    // Longer than an AWS ALB's 60 s idle timeout (Node's 5 s default causes intermittent 502s); headers above that.
    server.keepAliveTimeout = 65_000;
    server.headersTimeout = 66_000;
    await new Promise<void>((resolve, reject) => {
      server.once('listening', resolve);
      server.once('error', reject);
    });
    return {
      server,
      orm,
      stop: async () => {
        await new Promise<void>((resolve) => server.close(() => resolve()));
        for (const step of undo.reverse()) await step();
      },
    };
  } catch (err) {
    for (const step of undo.reverse()) await step();
    throw err;
  }
}

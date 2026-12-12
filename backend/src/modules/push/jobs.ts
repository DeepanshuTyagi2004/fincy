import type { PgBoss } from 'pg-boss';
import type { Orm } from '../../db/orm.js';
import { runPushJob, type PushEnqueue, type PushJob, type PushPort } from './push.service.js';

export const PUSH_QUEUE = 'push.send';

/** Creates the queue (retried with backoff, so a short FCM outage loses nothing), starts the worker and returns the enqueuer. */
export async function registerPushJobs(boss: PgBoss, orm: Orm, port: PushPort): Promise<PushEnqueue> {
  await boss.createQueue(PUSH_QUEUE);
  await boss.work<PushJob>(PUSH_QUEUE, async (jobs) => {
    for (const job of jobs) await runPushJob(orm.em.fork(), port, job.data);
  });
  return async (job) => {
    await boss.send(PUSH_QUEUE, job, { retryLimit: 3, retryDelay: 10, retryBackoff: true, expireInSeconds: 120 });
  };
}

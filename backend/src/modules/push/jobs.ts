import type { PgBoss } from 'pg-boss';
import type { Orm } from '../../db/orm.js';
import { runPushJob, type PushEnqueue, type PushJob, type PushPort } from './push.service.js';

export const PUSH_QUEUE = 'push.send';

/**
 * The job text has names and amounts. A job is deleted once sent or given up on. These are for the ones no
 * worker finishes (a stopped process): a finished one goes at pg-boss's next maintenance pass (daily), and one
 * never picked up after an hour, when the notification is stale anyway.
 */
const KEEP = { retentionSeconds: 3600, deleteAfterSeconds: 1 };

/** Creates the queue (retried with backoff, so a short FCM outage loses nothing), starts the worker and returns the enqueuer. */
export async function registerPushJobs(boss: PgBoss, orm: Orm, port: PushPort): Promise<PushEnqueue> {
  await boss.createQueue(PUSH_QUEUE);
  await boss.work<PushJob, void, { includeMetadata: true }>(PUSH_QUEUE, { includeMetadata: true }, async (jobs) => {
    for (const job of jobs) {
      try {
        await runPushJob(orm.em.fork(), port, job.data);
      } catch (err) {
        if (job.retryCount < job.retryLimit) throw err;
        console.error('push_send_failed');
      }
      // Delete, not just complete or fail: either would keep the text in the job table.
      await boss.deleteJob(PUSH_QUEUE, job.id);
    }
  });
  return async (job) => {
    await boss.send(PUSH_QUEUE, job, { retryLimit: 3, retryDelay: 10, retryBackoff: true, expireInSeconds: 120, ...KEEP });
  };
}

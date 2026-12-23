import type { PgBoss } from 'pg-boss';
import type { Orm } from '../../db/orm.js';
import type { ReconcileResult } from './service.js';

export const RECONCILE_QUEUE = 'billing-reconcile';
/** 03:00 UTC daily (08:30 IST). */
export const RECONCILE_CRON = '0 3 * * *';
/** One store call per live purchase takes a while; past this pg-boss gives the job up and starts it again. */
const RECONCILE_EXPIRES = 6 * 3600;

/** Creates the queue, schedules the daily run and starts the worker. */
export async function registerBillingJobs(
  boss: PgBoss,
  orm: Orm,
  reconcile: (em: ReturnType<Orm['em']['fork']>) => Promise<ReconcileResult>,
): Promise<void> {
  await boss.createQueue(RECONCILE_QUEUE);
  await boss.schedule(RECONCILE_QUEUE, RECONCILE_CRON, null, { expireInSeconds: RECONCILE_EXPIRES });
  await boss.work(RECONCILE_QUEUE, async () => {
    const result = await reconcile(orm.em.fork());
    console.info('billing_reconcile', result);
  });
}

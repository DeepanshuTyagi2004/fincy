import { PgBoss } from 'pg-boss';
import type { Config } from '../config.js';

/**
 * Boots pg-boss on the app database (it keeps its tables in its own `pgboss`
 * schema). Feature tasks register queues and workers on the returned instance.
 * Call `stop()` on shutdown.
 */
export async function startJobs(config: Pick<Config, 'DATABASE_URL'>): Promise<PgBoss> {
  const boss = new PgBoss(config.DATABASE_URL);
  // Without a listener, a background error would crash the process.
  boss.on('error', (err) => console.error('jobs_error', { name: err.name }));
  await boss.start();
  return boss;
}

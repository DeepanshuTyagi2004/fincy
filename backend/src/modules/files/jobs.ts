import type { PgBoss } from 'pg-boss';
import type { Orm } from '../../db/orm.js';
import { purgeBankSamples } from '../bank-requests/bank-requests.routes.js';
import type { BlobStore } from './blob-store.js';
import { purgeUnattachedFiles } from './file-attach.js';

export const FILE_PURGE_QUEUE = 'files-purge';
/** Every hour, on the hour. */
export const FILE_PURGE_CRON = '0 * * * *';

/** Creates the queue, schedules the hourly purge (unattached files, old bank samples) and starts the worker. */
export async function registerFileJobs(boss: PgBoss, orm: Orm, blobs: BlobStore): Promise<void> {
  await boss.createQueue(FILE_PURGE_QUEUE);
  await boss.schedule(FILE_PURGE_QUEUE, FILE_PURGE_CRON);
  await boss.work(FILE_PURGE_QUEUE, async () => {
    // First, so a photo store failure does not hold samples past their 180 days.
    console.info('bank_samples_purge', { cleared: await purgeBankSamples(orm.em.fork(), new Date()) });
    console.info('files_purge', { removed: await purgeUnattachedFiles(orm.em.fork(), blobs, new Date()) });
  });
}

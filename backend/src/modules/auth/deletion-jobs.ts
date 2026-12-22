import type { EntityManager } from '@mikro-orm/postgresql';
import { fromKysely, type KyselyTransactionLike, type PgBoss } from 'pg-boss';
import type { Orm } from '../../db/orm.js';
import { cancelPlayRenewals } from '../billing/account-deletion.js';
import type { PlayVerifier } from '../billing/store.js';
import { UserSchema } from '../users/user.entity.js';
import type { FirebaseAdmin } from './firebase.js';

export const DELETION_QUEUE = 'account-deletion-followups';
/** A minute apart at first, doubling to every 6 hours: about two weeks before the job is marked failed. */
const RETRY = { retryLimit: 60, retryDelay: 60, retryBackoff: true, retryDelayMax: 6 * 3600 };

/** One follow-up per job, so each retries on its own. It holds only the id the retry needs. */
export type DeletionJob = { userId: string } | { firebaseUid: string };
/** Queues the follow-ups on the deletion's own transaction: they commit with it or not at all. */
export type DeletionEnqueue = (tem: EntityManager, userId: string, firebaseUids: string[]) => Promise<void>;

export interface DeletionDeps {
  play: Pick<PlayVerifier, 'cancelSubscription'>;
  firebase: Pick<FirebaseAdmin, 'deleteUser'>;
}

/** Safe to run again. Throws to be retried. */
export async function runDeletionJob(em: EntityManager, { play, firebase }: DeletionDeps, job: DeletionJob): Promise<void> {
  if ('userId' in job) return cancelPlayRenewals(play, em, job.userId);
  // The person may have signed in again while this waited, which reopens an account on the same Firebase user.
  if ((await em.count(UserSchema, { firebaseUid: job.firebaseUid, deletedAt: null })) > 0) return;
  try {
    await firebase.deleteUser(job.firebaseUid);
  } catch (err) {
    if ((err as { code?: unknown }).code === 'auth/user-not-found') return;
    console.error('firebase_delete_failed');
    // A fresh error: pg-boss stores what is thrown, and the provider's message can name the user.
    throw new Error('firebase_delete_failed');
  }
}

/** Creates the queue, starts the worker and returns the enqueuer. */
export async function registerDeletionJobs(boss: PgBoss, orm: Orm, deps: DeletionDeps): Promise<DeletionEnqueue> {
  await boss.createQueue(DELETION_QUEUE);
  await boss.work<DeletionJob, void, { includeMetadata: true }>(DELETION_QUEUE, { includeMetadata: true }, async (jobs) => {
    for (const job of jobs) {
      try {
        await runDeletionJob(orm.em.fork(), deps, job.data);
      } catch (err) {
        // The last try: nothing runs it again, so say so once, in code words only.
        if (job.retryCount >= job.retryLimit) {
          console.error('account_deletion_followup_failed', { followUp: 'userId' in job.data ? 'play_cancel' : 'firebase_delete' });
        }
        throw err;
      }
      // Delete, not just complete: a completed job would keep the id for days.
      await boss.deleteJob(DELETION_QUEUE, job.id);
    }
  });
  return async (tem, userId, firebaseUids) => {
    const db = fromKysely(tem.getTransactionContext<KyselyTransactionLike>()!);
    for (const job of [{ userId }, ...firebaseUids.map((firebaseUid) => ({ firebaseUid }))]) {
      await boss.send(DELETION_QUEUE, job, { ...RETRY, db });
    }
  };
}

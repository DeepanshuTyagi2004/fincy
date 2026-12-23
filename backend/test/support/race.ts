import type { TestDb } from './db.js';

/**
 * A fixed interleaving of two real transactions. `lock` (a statement that locks a row or takes an advisory
 * lock) is held while `first` runs into it; `second` then starts, and the lock is let go only once `second`
 * has finished or is waiting too. So `second` always meets `first` in the middle of its work.
 */
export async function interleave<A, B>(
  db: TestDb,
  lock: { sql: string; params: unknown[] },
  first: () => PromiseLike<A>,
  second: () => PromiseLike<B>,
): Promise<[A, B]> {
  // pg_stat_activity is frozen per transaction: ask outside the holder's.
  const waiting = async (): Promise<number> =>
    Number(
      (
        await db.orm.em
          .fork()
          .execute(`select count(*) as n from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'`)
      )[0]!.n,
    );
  const until = async (done: () => Promise<boolean>) => {
    for (const end = Date.now() + 5000; !(await done()); ) {
      if (Date.now() > end) throw new Error('interleave: nothing is waiting');
      await new Promise((r) => setTimeout(r, 10));
    }
  };
  let a!: Promise<A>;
  let b!: Promise<B>;
  await db.orm.em.fork().transactional(async (holder) => {
    await holder.execute(lock.sql, lock.params as never[]);
    a = Promise.resolve(first());
    await until(async () => (await waiting()) >= 1);
    let settled = false;
    b = Promise.resolve(second()).finally(() => (settled = true));
    await until(async () => settled || (await waiting()) >= 2);
  });
  return Promise.all([a, b]);
}

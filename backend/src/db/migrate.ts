import type { Orm } from './orm.js';

/**
 * Applies pending migrations, one process at a time: instances that start together would otherwise
 * run the same migration at once (MikroORM takes no lock). The advisory lock belongs to the
 * transaction the migrations run in, so it is released on commit, rollback or a lost connection.
 */
export async function migrate(orm: Orm): Promise<void> {
  await orm.em.fork().transactional(async (em) => {
    await em.execute('select pg_advisory_xact_lock(hashtextextended(?, 0))', ['migrations']);
    await orm.migrator.up({ transaction: em.getTransactionContext() });
  });
}

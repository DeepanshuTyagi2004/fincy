import { describe, expect, it } from 'vitest';
import { createOrm } from '../../src/db/orm.js';
import { migrate } from '../../src/db/migrate.js';
import { withEmptyOrm } from '../support/db.js';

async function hasPgcrypto(orm: { em: { getConnection(): { execute(sql: string): Promise<unknown[]> } } }) {
  const rows = await orm.em.getConnection().execute("select 1 from pg_extension where extname = 'pgcrypto'");
  return rows.length === 1;
}

describe('migrations', () => {
  it('run up and down on an empty database', async () => {
    await withEmptyOrm(async (orm) => {
      expect(await hasPgcrypto(orm)).toBe(false);

      const applied = await orm.migrator.up();
      expect(applied.length).toBeGreaterThan(0);
      expect(await hasPgcrypto(orm)).toBe(true);
      expect(await orm.migrator.getPending()).toHaveLength(0);

      await orm.migrator.down({ to: 0 });
      expect(await hasPgcrypto(orm)).toBe(false);
      expect(await orm.migrator.getPending()).toHaveLength(applied.length);
    });
  });

  it('is idempotent when run twice', async () => {
    await withEmptyOrm(async (orm) => {
      await orm.migrator.up();
      expect(await orm.migrator.up()).toHaveLength(0);
    });
  });
});

describe('schema drift guard', () => {
  it('has no pending schema update after migrations (entities match migrations)', async () => {
    await withEmptyOrm(async (orm) => {
      await orm.migrator.up();
      expect(await orm.schema.getUpdateSchemaSQL()).toBe('');
    });
  });
});

describe('split_edit migration', () => {
  it('backfills occurred_on from the IST creation day of existing splits', async () => {
    await withEmptyOrm(async (orm) => {
      await orm.migrator.up({ to: 'Migration20261209000100_comp_grants' });
      const conn = orm.em.getConnection();
      const uid = crypto.randomUUID();
      await conn.execute(`insert into users (id, created_at, updated_at) values ('${uid}', now(), now())`);
      // 20:00 UTC on 11 Dec is already 12 Dec in IST.
      await conn.execute(
        `insert into splits (id, created_at, updated_at, created_by_id, payer_id, paise) values ('${crypto.randomUUID()}', '2026-12-11T20:00:00Z', now(), '${uid}', '${uid}', 100)`,
      );
      await orm.migrator.up();
      const [row] = (await conn.execute(`select to_char(occurred_on, 'YYYY-MM-DD') as d from splits`)) as { d: string }[];
      expect(row!.d).toBe('2026-12-12');
    });
  });
});

describe('migrate', () => {
  it('removes investments registry votes and refuses new ones, and down allows them again (#213)', async () => {
    await withEmptyOrm(async (orm) => {
      await orm.migrator.up({ to: 'Migration20261223000300_settle_up' });
      const sql = (query: string) => orm.em.fork().execute(query);
      const id = crypto.randomUUID();
      await sql(`insert into users (id, created_at, updated_at) values ('${id}', now(), now())`);
      const vote = (hash: string, category: string) =>
        sql(`insert into registry_votes (id, created_at, updated_at, user_id, upi_hash, category)
             values (gen_random_uuid(), now(), now(), '${id}', '${hash}', '${category}')`);
      await vote('a', 'investments');
      await vote('b', 'food');
      await orm.migrator.up({ to: 'Migration20261223000400_registry_no_investments' });
      expect(await sql('select category from registry_votes')).toEqual([{ category: 'food' }]);
      await expect(vote('c', 'investments')).rejects.toThrow(/registry_votes_category_check/);
      await expect(vote('d', 'health')).rejects.toThrow(/registry_votes_category_check/);
      await orm.migrator.down({ to: 'Migration20261223000300_settle_up' });
      await vote('c', 'investments');
    });
  });

  it('runs each migration once when several instances start together', async () => {
    await withEmptyOrm(async (orm, db) => {
      const others = await Promise.all([createOrm(db.config), createOrm(db.config)]);
      try {
        await Promise.all([orm, ...others].map(migrate));
        expect(await orm.migrator.getPending()).toHaveLength(0);
        const rows = (await orm.em.getConnection().execute('select name from mikro_orm_migrations')) as { name: string }[];
        expect(new Set(rows.map((r) => r.name)).size).toBe(rows.length);
      } finally {
        await Promise.all(others.map((o) => o.close(true)));
      }
    });
  });

  it('releases the lock when a migration fails', async () => {
    await withEmptyOrm(async (orm) => {
      const conn = orm.em.getConnection();
      // Already there, so the users migration fails part way through the run.
      await conn.execute('create table users (id int)');
      await expect(migrate(orm)).rejects.toThrow();
      expect(await conn.execute("select 1 from pg_locks where locktype = 'advisory' and database = (select oid from pg_database where datname = current_database())")).toHaveLength(0);
      await conn.execute('drop table users');
      await migrate(orm);
      expect(await orm.migrator.getPending()).toHaveLength(0);
    });
  });
});

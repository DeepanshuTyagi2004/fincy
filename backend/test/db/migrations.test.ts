import { describe, expect, it } from 'vitest';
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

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

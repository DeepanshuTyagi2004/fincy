import { randomBytes } from 'node:crypto';
import pg from 'pg';
import { loadConfig, type Config } from '../../src/config.js';
import { createOrm, type Orm } from '../../src/db/orm.js';
import { generateTestKeys } from './keys.js';

const ADMIN_URL =
  process.env.TEST_DATABASE_ADMIN_URL ?? 'postgres://fincy:fincy@localhost:5433/postgres';

export interface EmptyDb {
  config: Config;
  url: string;
  drop(): Promise<void>;
}

async function admin<T>(fn: (client: pg.Client) => Promise<T>): Promise<T> {
  const client = new pg.Client({ connectionString: ADMIN_URL });
  await client.connect();
  try {
    return await fn(client);
  } finally {
    await client.end();
  }
}

/** Creates a fresh, empty database (no migrations). Used by migration tests. */
export async function emptyDb(): Promise<EmptyDb> {
  const name = `fincy_test_${randomBytes(6).toString('hex')}`;
  await admin((c) => c.query(`CREATE DATABASE ${name}`));
  const url = new URL(ADMIN_URL);
  url.pathname = `/${name}`;
  const keys = await generateTestKeys();
  const config = loadConfig({
    NODE_ENV: 'test',
    DATABASE_URL: url.toString(),
    JWT_PRIVATE_KEY: keys.privateKey,
    JWT_PUBLIC_KEY: keys.publicKey,
    REGISTRY_SALT: 'test-salt',
  });
  return {
    config,
    url: url.toString(),
    drop: () => admin((c) => c.query(`DROP DATABASE IF EXISTS ${name} WITH (FORCE)`)).then(() => undefined),
  };
}

export interface TestDb extends EmptyDb {
  orm: Orm;
  close(): Promise<void>;
}

/** Fresh database with all migrations applied. Call `close()` in afterAll. */
export async function testDb(): Promise<TestDb> {
  const db = await emptyDb();
  const orm = await createOrm(db.config);
  await orm.migrator.up();
  return {
    ...db,
    orm,
    close: async () => {
      await orm.close(true);
      await db.drop();
    },
  };
}

/** Runs `fn` against an ORM on an empty database, without migrating. */
export async function withEmptyOrm<T>(fn: (orm: Orm, db: EmptyDb) => Promise<T>): Promise<T> {
  const db = await emptyDb();
  const orm = await createOrm(db.config);
  try {
    return await fn(orm, db);
  } finally {
    await orm.close(true);
    await db.drop();
  }
}

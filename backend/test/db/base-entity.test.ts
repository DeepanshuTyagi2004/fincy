import { defineEntity, p } from '@mikro-orm/core';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { BaseSchema } from '../../src/db/base.entity.js';
import { createOrm, type Orm } from '../../src/db/orm.js';
import { emptyDb, type EmptyDb } from '../support/db.js';

const ThingSchema = defineEntity({
  name: 'Thing',
  extends: BaseSchema,
  properties: { label: p.string() },
});

let db: EmptyDb;
let orm: Orm;
beforeAll(async () => {
  db = await emptyDb();
  orm = await createOrm(db.config, [ThingSchema as never]);
  await orm.schema.create();
});
afterAll(async () => {
  await orm.close(true);
  await db.drop();
});

describe('BaseSchema', () => {
  it('generates a uuid id and UTC timestamps, and bumps updatedAt on update', async () => {
    const em = orm.em.fork();
    const thing = em.create(ThingSchema, { label: 'a' });
    await em.flush();
    expect(thing.id).toMatch(/^[0-9a-f-]{36}$/);
    const created = thing.updatedAt;
    expect(created).toBeInstanceOf(Date);

    await new Promise((r) => setTimeout(r, 5));
    thing.label = 'b';
    await em.flush();
    expect(thing.updatedAt.getTime()).toBeGreaterThan(created.getTime());
    expect(thing.createdAt.getTime()).toBeLessThanOrEqual(created.getTime());
  });
});

import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../../src/app.js';
import { signAccessToken } from '../../../src/http/access-token.js';
import { GroupInviteSchema, GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createUser } from '../../support/users.js';

let db: TestDb;
let app: ReturnType<typeof createApp>;

beforeAll(async () => {
  db = await testDb();
  app = createApp({ orm: db.orm, config: db.config });
});
afterAll(async () => {
  await app.locals.close();
  await db.close();
});

const auth = async (id: string) => `Bearer ${await signAccessToken(db.config, id)}`;
const user = () => createUser(db.orm.em.fork());

/** Joining by a code was removed (#183); the `group_invites` table stays, unused, until a later migration drops it. */
describe('join by code is gone', () => {
  it('the join and code routes answer 404', async () => {
    const a = await user();
    const em = db.orm.em.fork();
    const g = em.create(GroupSchema, { name: 'G', createdBy: a.id } as never);
    em.create(GroupMemberSchema, { group: g.id, user: a.id } as never);
    await em.flush();
    const token = await auth(a.id);
    const join = await request(app).post('/v1/groups/join').set('Authorization', token).send({ code: 'ABCDEFGH' });
    const make = await request(app).post(`/v1/groups/${g.id}/invites`).set('Authorization', token);
    const revoke = await request(app).delete(`/v1/groups/${g.id}/invites/ABCDEFGH`).set('Authorization', token);
    expect([join.status, make.status, revoke.status]).toEqual([404, 404, 404]);
  });
});

describe('deletion cleanup', () => {
  it('still removes the old code rows created by the deleted user, keeps others', async () => {
    const a = await user();
    const b = await user();
    const em = db.orm.em.fork();
    const g = em.create(GroupSchema, { name: 'G', createdBy: a.id } as never);
    em.create(GroupMemberSchema, { group: g.id, user: a.id } as never);
    em.create(GroupMemberSchema, { group: g.id, user: b.id } as never);
    const expiresAt = new Date('2027-01-01T00:00:00Z');
    em.create(GroupInviteSchema, { group: g.id, createdBy: a.id, code: 'AAAAAAAA', expiresAt } as never);
    em.create(GroupInviteSchema, { group: g.id, createdBy: b.id, code: 'BBBBBBBB', expiresAt } as never);
    await em.flush();
    await db.orm.em.fork().transactional((tx) => cleanupDeletedAccount(tx, a.id));
    const left = (await db.orm.em.fork().find(GroupInviteSchema, { group: g.id })).map((i) => i.code);
    expect(left).toEqual(['BBBBBBBB']);
  });
});

import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { DeviceSchema, UserSchema } from '../../../src/modules/users/user.entity.js';
import { testDb, type TestDb } from '../../support/db.js';
import { createDevice, createUser } from '../../support/users.js';

let db: TestDb;
beforeAll(async () => {
  db = await testDb();
});
afterAll(() => db.close());

describe('users', () => {
  it('applies defaults', async () => {
    const em = db.orm.em.fork();
    const u = await createUser(em, { phoneE164: null });
    em.clear();
    const row = await em.findOneOrFail(UserSchema, u.id);
    expect(row).toMatchObject({ name: 'User ' + row.name.slice(5), orbHue: 'violet', language: 'en', registryOptIn: false, email: null });
  });

  it.each([['phoneE164'], ['firebaseUid'], ['referralCode']])('%s is unique', async (field) => {
    const em = db.orm.em.fork();
    const v = `${field}-dup`;
    await createUser(em, { [field]: v });
    await expect(createUser(db.orm.em.fork(), { [field]: v })).rejects.toThrow(/unique|duplicate/i);
  });

  it('allows many users with null phone and uid', async () => {
    await createUser(db.orm.em.fork(), { phoneE164: null });
    await createUser(db.orm.em.fork(), { phoneE164: null });
  });
});

describe('devices', () => {
  it('unique per (user, deviceId), allowed across users', async () => {
    const em = db.orm.em.fork();
    const a = await createUser(em);
    const b = await createUser(em);
    await createDevice(em, a.id, { deviceId: 'd1' });
    await createDevice(em, b.id, { deviceId: 'd1' });
    await expect(createDevice(db.orm.em.fork(), a.id, { deviceId: 'd1' })).rejects.toThrow(/unique|duplicate/i);
  });

  it('cascades on user delete', async () => {
    const em = db.orm.em.fork();
    const u = await createUser(em);
    const d = await createDevice(em, u.id);
    expect(d.firstSeen).toBeInstanceOf(Date);
    await em.nativeDelete(UserSchema, { id: u.id });
    expect(await em.count(DeviceSchema, { deviceId: d.deviceId })).toBe(0);
  });
});

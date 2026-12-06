import type { EntityManager } from '@mikro-orm/postgresql';
import { DeviceSchema, UserSchema } from '../../src/modules/users/user.entity.js';

let seq = 0;

/** Inserts and flushes a user with a unique phone. */
export async function createUser(em: EntityManager, overrides: Record<string, unknown> = {}) {
  const n = ++seq;
  const user = em.create(UserSchema, {
    phoneE164: `+9198${String(n).padStart(8, '0')}`,
    name: `User ${n}`,
    ...overrides,
  } as never);
  await em.flush();
  return user;
}

/** Inserts and flushes an android device for `userId`. */
export async function createDevice(em: EntityManager, userId: string, overrides: Record<string, unknown> = {}) {
  const device = em.create(DeviceSchema, {
    user: userId,
    deviceId: `device-${++seq}`,
    platform: 'android',
    ...overrides,
  } as never);
  await em.flush();
  return device;
}

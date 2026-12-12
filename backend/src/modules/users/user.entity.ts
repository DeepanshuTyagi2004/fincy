import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';

export const ORB_HUES = ['azure', 'violet', 'rose', 'amber', 'emerald', 'cyan', 'fuchsia', 'pearl'] as const;
export type OrbHue = (typeof ORB_HUES)[number];

export const UserSchema = defineEntity({
  name: 'User',
  tableName: 'users',
  extends: BaseSchema,
  properties: {
    phoneE164: p.string().unique().nullable(),
    firebaseUid: p.string().unique().nullable(),
    truecallerId: p.string().nullable(),
    name: p.string().default(''),
    email: p.string().nullable(),
    orbHue: p.enum(ORB_HUES).default('violet'),
    language: p.string().default('en'),
    registryOptIn: p.boolean().default(false),
    /** Split and invite notifications (push). */
    splitPush: p.boolean().default(true),
    referralCode: p.string().unique().nullable(),
    deletedAt: p.datetime().nullable(),
  },
});

export const DEVICE_PLATFORMS = ['android', 'ios'] as const;

export const DeviceSchema = defineEntity({
  name: 'Device',
  tableName: 'devices',
  extends: BaseSchema,
  uniques: [{ properties: ['user', 'deviceId'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    deviceId: p.string(),
    platform: p.enum(DEVICE_PLATFORMS),
    attestKeyId: p.string().nullable(),
    devicePublicKey: p.text().nullable(),
    firstSeen: p.datetime().onCreate(() => new Date()),
    lastSeen: p.datetime().onCreate(() => new Date()),
    revokedAt: p.datetime().nullable(),
  },
});

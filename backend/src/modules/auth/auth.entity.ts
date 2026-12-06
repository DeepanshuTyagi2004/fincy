import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';

/** Only the SHA-256 of the opaque token is stored. One family per sign-in. */
export const RefreshTokenSchema = defineEntity({
  name: 'RefreshToken',
  tableName: 'refresh_tokens',
  extends: BaseSchema,
  indexes: [{ properties: ['familyId'] }, { properties: ['user'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    deviceId: p.string(),
    familyId: p.uuid(),
    parentId: p.uuid().nullable(),
    tokenHash: p.string().unique(),
    usedAt: p.datetime().nullable(),
    revokedAt: p.datetime().nullable(),
    expiresAt: p.datetime(),
  },
});

export const SECURITY_EVENT_KINDS = ['new_device_sign_in'] as const;

/** Recorded for a user so their other devices can be told (notifications task). */
export const SecurityEventSchema = defineEntity({
  name: 'SecurityEvent',
  tableName: 'security_events',
  extends: BaseSchema,
  indexes: [{ properties: ['user'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    kind: p.enum(SECURITY_EVENT_KINDS),
    deviceId: p.string(),
    deliveredAt: p.datetime().nullable(),
  },
});

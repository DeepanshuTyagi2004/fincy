import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';

export const PUSH_PLATFORMS = ['android', 'ios'] as const;

/**
 * One FCM registration token per installed app instance. A token is a device identifier: it is never logged,
 * never returned by the API, and a token that appears on another account moves to it (a shared or sold phone).
 */
export const PushTokenSchema = defineEntity({
  name: 'PushToken',
  tableName: 'push_tokens',
  extends: BaseSchema,
  uniques: [{ properties: ['user', 'deviceId'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    deviceId: p.string(),
    token: p.text().unique(),
    platform: p.enum(PUSH_PLATFORMS),
  },
});

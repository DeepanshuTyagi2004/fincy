import { MikroORM } from '@mikro-orm/postgresql';
import { Migrator } from '@mikro-orm/migrations';
import type { Config } from '../config.js';
import { BaseSchema } from './base.entity.js';
import { RateLimitSchema } from './rate-limit.entity.js';
import { DeviceSchema, UserSchema } from '../modules/users/user.entity.js';
import {
  ConnectionSchema,
  GroupMemberInviteSchema,
  GroupInviteSchema,
  GroupMemberSchema,
  GroupSchema,
  SettlementSchema,
  SplitCounterSchema,
  SplitSchema,
  SplitShareSchema,
  SplitTicketSchema,
} from '../modules/splits/splits.entity.js';
import {
  CompGrantSchema,
  EntitlementEventSchema,
  EntitlementSchema,
  StoreNotificationSchema,
  StorePurchaseSchema,
} from '../modules/billing/billing.entity.js';
import { ReferralRedemptionSchema } from '../modules/referrals/referral.entity.js';
import { RefreshTokenSchema, SecurityEventSchema } from '../modules/auth/auth.entity.js';
import { RegistryVoteSchema } from '../modules/registry/registry.entity.js';
import { BankRequestSchema } from '../modules/bank-requests/bank-request.entity.js';
import { PushTokenSchema } from '../modules/push/push.entity.js';
import { FileSchema } from '../modules/files/files.entity.js';
import { migrationsList } from './migrations/index.js';

/** Entities for discovery. Feature modules append their schemas here. */
export const entities = [
  BaseSchema,
  RateLimitSchema,
  UserSchema,
  DeviceSchema,
  RefreshTokenSchema,
  SecurityEventSchema,
  GroupSchema,
  GroupMemberSchema,
  SplitSchema,
  SplitShareSchema,
  SettlementSchema,
  SplitCounterSchema,
  SplitTicketSchema,
  ReferralRedemptionSchema,
  RegistryVoteSchema,
  BankRequestSchema,
  GroupInviteSchema,
  StorePurchaseSchema,
  EntitlementSchema,
  StoreNotificationSchema,
  EntitlementEventSchema,
  CompGrantSchema,
  FileSchema,
  GroupMemberInviteSchema,
  ConnectionSchema,
  PushTokenSchema,
];

export async function createOrm(config: Pick<Config, 'DATABASE_URL'>, extraEntities: typeof entities = []) {
  return MikroORM.init({
    clientUrl: config.DATABASE_URL,
    entities: [...entities, ...extraEntities],
    extensions: [Migrator],
    migrations: { migrationsList, transactional: true, allOrNothing: true, snapshot: false },
    discovery: { warnWhenNoEntities: false },
    // Every request gets `orm.em.fork()`; the global EM must never be used.
    allowGlobalContext: false,
  });
}

export type Orm = Awaited<ReturnType<typeof createOrm>>;

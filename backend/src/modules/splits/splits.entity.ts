import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';

export const GroupSchema = defineEntity({
  name: 'Group',
  tableName: 'groups',
  extends: BaseSchema,
  indexes: [{ properties: ['createdBy'] }],
  properties: {
    name: p.string(),
    createdBy: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
  },
});

/** Fincy users only (non-user members stay on the device, decisions #25/#43). */
export const GroupMemberSchema = defineEntity({
  name: 'GroupMember',
  tableName: 'group_members',
  extends: BaseSchema,
  indexes: [{ properties: ['user'] }],
  uniques: [{ properties: ['group', 'user'] }],
  properties: {
    group: () => p.manyToOne(GroupSchema).deleteRule('cascade').updateRule('cascade'),
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
  },
});

/** Reusable until `expiresAt` or `revokedAt`; at most MAX_INVITE_JOINS first-time joins. */
export const GroupInviteSchema = defineEntity({
  name: 'GroupInvite',
  tableName: 'group_invites',
  extends: BaseSchema,
  indexes: [{ properties: ['group'] }, { properties: ['createdBy'] }],
  properties: {
    group: () => p.manyToOne(GroupSchema).deleteRule('cascade').updateRule('cascade'),
    createdBy: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    code: p.string().length(8).unique(),
    expiresAt: p.datetime(),
    revokedAt: p.datetime().nullable(),
    joinCount: p.integer().default(0),
  },
});

export const SplitSchema = defineEntity({
  name: 'Split',
  tableName: 'splits',
  extends: BaseSchema,
  indexes: [{ properties: ['group'] }, { properties: ['createdBy'] }, { properties: ['payer'] }],
  properties: {
    group: () => p.manyToOne(GroupSchema).deleteRule('cascade').updateRule('cascade').nullable(),
    createdBy: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    payer: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    paise: p.integer(),
    note: p.string().nullable(),
  },
});

export const SplitShareSchema = defineEntity({
  name: 'SplitShare',
  tableName: 'split_shares',
  extends: BaseSchema,
  indexes: [{ properties: ['user'] }],
  uniques: [{ properties: ['split', 'user'] }],
  properties: {
    split: () => p.manyToOne(SplitSchema).deleteRule('cascade').updateRule('cascade'),
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    paise: p.integer(),
  },
});

export const SETTLEMENT_DIRECTIONS = ['paid', 'received'] as const;

/** A record that money moved outside Fincy. Fincy never moves money. */
export const SettlementSchema = defineEntity({
  name: 'Settlement',
  tableName: 'settlements',
  extends: BaseSchema,
  indexes: [{ properties: ['user'] }, { properties: ['withUser'] }, { properties: ['group'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    withUser: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    group: () => p.manyToOne(GroupSchema).deleteRule('cascade').updateRule('cascade').nullable(),
    paise: p.integer(),
    direction: p.enum(SETTLEMENT_DIRECTIONS),
  },
});

/** Splits created by a user on one IST calendar day (`day` = YYYY-MM-DD). Row-locked per save. */
export const SplitCounterSchema = defineEntity({
  name: 'SplitCounter',
  tableName: 'split_counters',
  extends: BaseSchema,
  uniques: [{ properties: ['user', 'day'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    day: p.string().length(10),
    count: p.integer().default(0),
  },
});

/** Countdown ticket for splits 4-5 of the day. */
export const SplitTicketSchema = defineEntity({
  name: 'SplitTicket',
  tableName: 'split_tickets',
  extends: BaseSchema,
  indexes: [{ properties: ['user'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    day: p.string().length(10),
    issuedAt: p.datetime(),
    usedAt: p.datetime().nullable(),
  },
});

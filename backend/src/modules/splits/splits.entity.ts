import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';

export const GroupSchema = defineEntity({
  name: 'Group',
  tableName: 'groups',
  extends: BaseSchema,
  indexes: [{ properties: ['createdBy'] }],
  uniques: [{ properties: ['createdBy', 'clientId'] }],
  properties: {
    name: p.string(),
    createdBy: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    /** Set in the files task; no FK so a removed file never blocks the group. */
    photoFileId: p.uuid().nullable(),
    deletedAt: p.datetime().nullable(),
    /** The form's id: a retry after a lost reply answers with this group. Null for older apps. */
    clientId: p.uuid().nullable(),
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
    /** Set when the member leaves or is removed; null while they are in the group. */
    leftAt: p.datetime().nullable(),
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

export const MEMBER_INVITE_STATUSES = ['pending', 'accepted', 'rejected', 'cancelled'] as const;

/** An invite by user id: to a group, or (`group` null) a one-to-one connection request. */
export const GroupMemberInviteSchema = defineEntity({
  name: 'GroupMemberInvite',
  tableName: 'group_member_invites',
  extends: BaseSchema,
  indexes: [
    { properties: ['group'] },
    { properties: ['inviter'] },
    { properties: ['invitee'] },
    {
      name: 'group_member_invites_pending_group_index',
      expression: `create unique index "group_member_invites_pending_group_index" on "group_member_invites" ("group_id", "invitee_id") where "status" = 'pending' and "group_id" is not null`,
    },
    {
      name: 'group_member_invites_pending_pair_index',
      expression: `create unique index "group_member_invites_pending_pair_index" on "group_member_invites" (least("inviter_id", "invitee_id"), greatest("inviter_id", "invitee_id")) where "status" = 'pending' and "group_id" is null`,
    },
  ],
  properties: {
    group: () => p.manyToOne(GroupSchema).deleteRule('cascade').updateRule('cascade').nullable(),
    inviter: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    invitee: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    status: p.enum(MEMBER_INVITE_STATUSES),
    respondedAt: p.datetime().nullable(),
  },
});

/** An accepted one-to-one connection: each pair once, `userA` < `userB`. */
export const ConnectionSchema = defineEntity({
  name: 'Connection',
  tableName: 'connections',
  extends: BaseSchema,
  uniques: [{ properties: ['userA', 'userB'] }],
  indexes: [{ properties: ['userB'] }],
  checks: [{ name: 'connections_ordered_check', expression: '"user_a_id" < "user_b_id"' }],
  properties: {
    userA: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    userB: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
  },
});

export const SplitSchema = defineEntity({
  name: 'Split',
  tableName: 'splits',
  extends: BaseSchema,
  uniques: [{ properties: ['createdBy', 'clientId'] }],
  indexes: [
    { properties: ['group'] },
    { properties: ['createdBy'] },
    { properties: ['payer'] },
    { properties: ['updatedBy'] },
    { properties: ['deletedBy'] },
    {
      name: 'splits_group_id_occurred_on_created_at_index',
      expression: 'create index "splits_group_id_occurred_on_created_at_index" on "splits" ("group_id", "occurred_on" desc, "created_at" desc)',
    },
  ],
  properties: {
    group: () => p.manyToOne(GroupSchema).deleteRule('cascade').updateRule('cascade').nullable(),
    createdBy: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    payer: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    paise: p.integer(),
    note: p.string().length(1000).nullable(),
    /** IST calendar day the expense happened (YYYY-MM-DD). */
    occurredOn: p.string().columnType('date').defaultRaw("((now() AT TIME ZONE 'Asia/Kolkata'::text))::date"),
    updatedBy: () => p.manyToOne(UserSchema).deleteRule('set null').updateRule('cascade').nullable(),
    deletedAt: p.datetime().nullable(),
    deletedBy: () => p.manyToOne(UserSchema).deleteRule('set null').updateRule('cascade').nullable(),
    /** Random id of the form that saved the row, so a retry is answered instead of saved again. Null from older apps. */
    clientId: p.uuid().nullable(),
    /** SHA-256 of what the form sent: the same `clientId` with other content is refused. */
    clientHash: p.string().length(64).nullable(),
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
  uniques: [{ properties: ['user', 'clientId'] }],
  indexes: [
    { properties: ['user'] },
    { properties: ['withUser'] },
    { properties: ['group'] },
    { properties: ['deletedBy'] },
    { properties: ['settleUpId'] },
    {
      name: 'settlements_group_id_occurred_on_created_at_index',
      expression:
        'create index "settlements_group_id_occurred_on_created_at_index" on "settlements" ("group_id", "occurred_on" desc, "created_at" desc)',
    },
  ],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    withUser: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    group: () => p.manyToOne(GroupSchema).deleteRule('cascade').updateRule('cascade').nullable(),
    paise: p.integer(),
    direction: p.enum(SETTLEMENT_DIRECTIONS),
    /**
     * Shared by the rows of one settle-up divided over several groups, and the id of one of them, which also
     * holds its `clientId`. No FK: null for a settle-up with a single row.
     */
    settleUpId: p.uuid().nullable(),
    /** IST calendar day the payment happened (YYYY-MM-DD). */
    occurredOn: p.string().columnType('date').defaultRaw("((now() AT TIME ZONE 'Asia/Kolkata'::text))::date"),
    note: p.string().length(200).nullable(),
    deletedAt: p.datetime().nullable(),
    deletedBy: () => p.manyToOne(UserSchema).deleteRule('set null').updateRule('cascade').nullable(),
    /** Random id of the form that saved the row, so a retry is answered instead of saved again. Null from older apps. */
    clientId: p.uuid().nullable(),
    /** SHA-256 of what the form sent: the same `clientId` with other content is refused. */
    clientHash: p.string().length(64).nullable(),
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

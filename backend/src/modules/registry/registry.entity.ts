import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';

/** General categories only (decisions #20, #24). Sensitive ones are never accepted. */
export const REGISTRY_CATEGORIES = [
  'food',
  'groceries',
  'transport',
  'fuel',
  'shopping',
  'rent',
  'utilities',
  'subscriptions',
  'entertainment',
  'travel',
  'personal_transfer',
  'health',
  'investments',
  'other',
] as const;
export type RegistryCategory = (typeof REGISTRY_CATEGORIES)[number];

/** One row per (user, salted UPI hash). The raw UPI id is never stored. */
export const RegistryVoteSchema = defineEntity({
  name: 'RegistryVote',
  tableName: 'registry_votes',
  extends: BaseSchema,
  uniques: [{ properties: ['user', 'upiHash'] }],
  indexes: [{ properties: ['upiHash'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    upiHash: p.string().length(64),
    category: p.enum(REGISTRY_CATEGORIES),
  },
});

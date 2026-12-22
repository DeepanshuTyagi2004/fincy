import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';

/** One row per redeemed new account (`new_user_id` unique = once per account). */
export const ReferralRedemptionSchema = defineEntity({
  name: 'ReferralRedemption',
  tableName: 'referral_redemptions',
  extends: BaseSchema,
  indexes: [{ properties: ['referrer'] }],
  properties: {
    newUser: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade').unique(),
    /** HMAC of the referee's phone number (or Google/Apple user id; older rows: Firebase uid). Kept after deletion; null only on rows from before it existed. */
    refereeHash: p.string().length(64).nullable().unique(),
    referrer: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
  },
});

import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';

/** A bank the user asked Fincy to support: only the typed name, linked to the account id. */
export const BankRequestSchema = defineEntity({
  name: 'BankRequest',
  tableName: 'bank_requests',
  extends: BaseSchema,
  indexes: [{ properties: ['bankKey'] }],
  properties: {
    user: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    bankName: p.string().length(80),
    /** Lower-cased, whitespace-collapsed `bankName`, so spellings group together. */
    bankKey: p.string().length(80),
  },
});

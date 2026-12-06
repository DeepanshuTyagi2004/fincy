import { Migration } from '@mikro-orm/migrations';

/**
 * [table, column]: foreign keys that are queried by or cascade-deleted through
 * and have no index yet. Columns that lead a unique constraint are not listed
 * (devices, entitlements, registry_votes and split_counters by user_id,
 * group_members and split_shares by group_id / split_id).
 */
const INDEXES = [
  ['store_purchases', 'user_id'],
  ['store_purchases', 'linked_purchase_id'],
  ['entitlements', 'source_purchase_id'],
  ['groups', 'created_by_id'],
  ['group_members', 'user_id'],
  ['group_invites', 'group_id'],
  ['group_invites', 'created_by_id'],
  ['splits', 'group_id'],
  ['splits', 'created_by_id'],
  ['splits', 'payer_id'],
  ['split_shares', 'user_id'],
  ['settlements', 'user_id'],
  ['settlements', 'with_user_id'],
  ['settlements', 'group_id'],
  ['split_tickets', 'user_id'],
  ['referral_redemptions', 'referrer_id'],
] as const;

export class Migration20261206006000_fk_indexes extends Migration {
  override async up(): Promise<void> {
    for (const [t, c] of INDEXES) this.addSql(`create index "${t}_${c}_index" on "${t}" ("${c}");`);
  }

  override async down(): Promise<void> {
    for (const [t, c] of INDEXES) this.addSql(`drop index if exists "${t}_${c}_index";`);
  }
}

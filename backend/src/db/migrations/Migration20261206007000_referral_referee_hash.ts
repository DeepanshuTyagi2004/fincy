import { Migration } from '@mikro-orm/migrations';

/**
 * A keyed hash (HMAC-SHA256, server secret) of the referee's identity, kept after account
 * deletion, so one phone number (or Google/Apple identity) can redeem a referral only once.
 * Rows from before this migration have none (NULLs do not collide).
 */
export class Migration20261206007000_referral_referee_hash extends Migration {
  override async up(): Promise<void> {
    this.addSql('alter table "referral_redemptions" add column "referee_hash" varchar(64) null;');
    this.addSql('alter table "referral_redemptions" add constraint "referral_redemptions_referee_hash_unique" unique ("referee_hash");');
  }

  override async down(): Promise<void> {
    this.addSql('alter table "referral_redemptions" drop constraint "referral_redemptions_referee_hash_unique";');
    this.addSql('alter table "referral_redemptions" drop column "referee_hash";');
  }
}

import { Migration } from '@mikro-orm/migrations';

/** Shared UPI-ID category registry: one vote per (user, salted hash). */
export class Migration20261206004000_registry_votes extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "registry_votes" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "upi_hash" varchar(64) not null,
  "category" text check ("category" in ('food', 'groceries', 'transport', 'fuel', 'shopping', 'rent', 'utilities', 'subscriptions', 'entertainment', 'travel', 'personal_transfer', 'other')) not null,
  constraint "registry_votes_pkey" primary key ("id"));`);
    this.addSql('create index "registry_votes_upi_hash_index" on "registry_votes" ("upi_hash");');
    this.addSql(
      'alter table "registry_votes" add constraint "registry_votes_user_id_upi_hash_unique" unique ("user_id", "upi_hash");',
    );
    this.addSql(
      'alter table "registry_votes" add constraint "registry_votes_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop table if exists "registry_votes" cascade;');
  }
}

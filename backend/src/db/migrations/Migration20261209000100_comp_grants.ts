import { Migration } from '@mikro-orm/migrations';

/** Complimentary Premium grants made by support from the CLI, and the `comp` entitlement source (DECISIONS #113). */
export class Migration20261209000100_comp_grants extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "comp_grants" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "granted_by" varchar(255) not null,
  "reason" varchar(500) not null,
  "starts_at" timestamptz not null,
  "ends_at" timestamptz null,
  "revoked_at" timestamptz null,
  constraint "comp_grants_pkey" primary key ("id"));`);
    this.addSql('create index "comp_grants_user_id_index" on "comp_grants" ("user_id");');
    this.addSql(
      'alter table "comp_grants" add constraint "comp_grants_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );
    this.addSql('alter table "entitlements" drop constraint if exists "entitlements_source_check";');
    this.addSql(
      `alter table "entitlements" add constraint "entitlements_source_check" check ("source" in ('store', 'referral', 'comp'));`,
    );
  }

  override async down(): Promise<void> {
    this.addSql(`delete from "entitlements" where "source" = 'comp';`);
    this.addSql('alter table "entitlements" drop constraint if exists "entitlements_source_check";');
    this.addSql(
      `alter table "entitlements" add constraint "entitlements_source_check" check ("source" in ('store', 'referral'));`,
    );
    this.addSql('drop table if exists "comp_grants" cascade;');
  }
}

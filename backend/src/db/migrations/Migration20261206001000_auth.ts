import { Migration } from '@mikro-orm/migrations';

/** Refresh-token families and new-device security notices (docs/SECURITY.md section 6). */
export class Migration20261206001000_auth extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "refresh_tokens" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "device_id" varchar(255) not null,
  "family_id" uuid not null,
  "parent_id" uuid null,
  "token_hash" varchar(255) not null,
  "used_at" timestamptz null,
  "revoked_at" timestamptz null,
  "expires_at" timestamptz not null,
  constraint "refresh_tokens_pkey" primary key ("id"));`);
    this.addSql('alter table "refresh_tokens" add constraint "refresh_tokens_token_hash_unique" unique ("token_hash");');
    this.addSql('create index "refresh_tokens_family_id_index" on "refresh_tokens" ("family_id");');
    this.addSql('create index "refresh_tokens_user_id_index" on "refresh_tokens" ("user_id");');
    this.addSql(
      'alter table "refresh_tokens" add constraint "refresh_tokens_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );

    this.addSql(`create table "security_events" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "kind" text check ("kind" in ('new_device_sign_in')) not null,
  "device_id" varchar(255) not null,
  "delivered_at" timestamptz null,
  constraint "security_events_pkey" primary key ("id"));`);
    this.addSql('create index "security_events_user_id_index" on "security_events" ("user_id");');
    this.addSql(
      'alter table "security_events" add constraint "security_events_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop table if exists "security_events" cascade;');
    this.addSql('drop table if exists "refresh_tokens" cascade;');
  }
}

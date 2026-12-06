import { Migration } from '@mikro-orm/migrations';

/** Accounts and registered devices (docs/SECURITY.md section 4). */
export class Migration20261206000500_users_devices extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "users" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "phone_e164" varchar(255) null,
  "firebase_uid" varchar(255) null,
  "truecaller_id" varchar(255) null,
  "name" varchar(255) not null default '',
  "email" varchar(255) null,
  "orb_hue" text check ("orb_hue" in ('azure', 'violet', 'rose', 'amber', 'emerald', 'cyan', 'fuchsia', 'pearl')) not null default 'violet',
  "language" varchar(255) not null default 'en',
  "registry_opt_in" boolean not null default false,
  "referral_code" varchar(255) null,
  "deleted_at" timestamptz null,
  constraint "users_pkey" primary key ("id"));`);
    this.addSql('alter table "users" add constraint "users_phone_e164_unique" unique ("phone_e164");');
    this.addSql('alter table "users" add constraint "users_firebase_uid_unique" unique ("firebase_uid");');
    this.addSql('alter table "users" add constraint "users_referral_code_unique" unique ("referral_code");');

    this.addSql(`create table "devices" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "device_id" varchar(255) not null,
  "platform" text check ("platform" in ('android', 'ios')) not null,
  "attest_key_id" varchar(255) null,
  "device_public_key" text null,
  "first_seen" timestamptz not null,
  "last_seen" timestamptz not null,
  "revoked_at" timestamptz null,
  constraint "devices_pkey" primary key ("id"));`);
    this.addSql('alter table "devices" add constraint "devices_user_id_device_id_unique" unique ("user_id", "device_id");');
    this.addSql(
      'alter table "devices" add constraint "devices_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop table if exists "devices" cascade;');
    this.addSql('drop table if exists "users" cascade;');
  }
}

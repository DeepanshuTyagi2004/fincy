import { Migration } from '@mikro-orm/migrations';

const STATES = "'pending', 'active', 'grace', 'on_hold', 'paused', 'canceled', 'expired', 'revoked'";

/** Billing tables (docs/SECURITY.md section 4.1). */
export class Migration20261206002000_billing extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "store_purchases" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "platform" text check ("platform" in ('google', 'apple')) not null,
  "store_purchase_id" varchar(4096) not null,
  "product_id" varchar(255) not null,
  "account_link" varchar(255) null,
  "state" text check ("state" in (${STATES})) not null,
  "expires_at" timestamptz null,
  "acknowledged_at" timestamptz null,
  "revoked_at" timestamptz null,
  "linked_purchase_id" uuid null,
  "environment" text check ("environment" in ('production', 'sandbox')) not null,
  "raw_last_verified" jsonb null,
  constraint "store_purchases_pkey" primary key ("id"));`);
    this.addSql(
      'alter table "store_purchases" add constraint "store_purchases_platform_store_purchase_id_unique" unique ("platform", "store_purchase_id");',
    );
    this.addSql(
      'alter table "store_purchases" add constraint "store_purchases_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );
    this.addSql(
      'alter table "store_purchases" add constraint "store_purchases_linked_purchase_id_foreign" foreign key ("linked_purchase_id") references "store_purchases" ("id") on update cascade on delete set null;',
    );

    this.addSql(`create table "entitlements" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "entitlement" varchar(255) not null,
  "source" text check ("source" in ('store', 'referral')) not null,
  "source_purchase_id" uuid null,
  "state" text check ("state" in (${STATES})) not null,
  "valid_until" timestamptz null,
  constraint "entitlements_pkey" primary key ("id"));`);
    this.addSql(
      'alter table "entitlements" add constraint "entitlements_user_id_entitlement_source_unique" unique ("user_id", "entitlement", "source");',
    );
    this.addSql(
      'alter table "entitlements" add constraint "entitlements_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );
    this.addSql(
      'alter table "entitlements" add constraint "entitlements_source_purchase_id_foreign" foreign key ("source_purchase_id") references "store_purchases" ("id") on update cascade on delete set null;',
    );

    this.addSql(`create table "store_notifications" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "platform" text check ("platform" in ('google', 'apple')) not null,
  "message_id" varchar(255) not null,
  "received_at" timestamptz not null,
  "signed_payload" text null,
  "notification_type" varchar(255) null,
  "purchase_id" uuid null,
  "processed_at" timestamptz null,
  "outcome" varchar(255) null,
  constraint "store_notifications_pkey" primary key ("id"));`);
    this.addSql(
      'alter table "store_notifications" add constraint "store_notifications_message_id_unique" unique ("message_id");',
    );

    this.addSql(`create table "entitlement_events" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "purchase_id" uuid null,
  "from_state" varchar(255) not null,
  "to_state" varchar(255) not null,
  "reason" varchar(255) not null,
  "actor" text check ("actor" in ('verify', 'notification', 'reconcile', 'support', 'referral')) not null,
  "at" timestamptz not null,
  constraint "entitlement_events_pkey" primary key ("id"));`);
    this.addSql(
      `create or replace function "entitlement_events_append_only_fn"() returns trigger as $$ begin raise exception 'entitlement_events is append-only'; end; $$ language plpgsql;`,
    );
    this.addSql(
      'create trigger "append_only" BEFORE UPDATE OR DELETE on "entitlement_events" for each ROW execute function "entitlement_events_append_only_fn"();',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop table if exists "entitlement_events" cascade;');
    this.addSql('drop function if exists "entitlement_events_append_only_fn"();');
    this.addSql('drop table if exists "store_notifications" cascade;');
    this.addSql('drop table if exists "entitlements" cascade;');
    this.addSql('drop table if exists "store_purchases" cascade;');
  }
}

import { Migration } from '@mikro-orm/migrations';

const base = `"id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null`;

function fk(table: string, col: string, ref: string): string {
  return `alter table "${table}" add constraint "${table}_${col}_foreign" foreign key ("${col}") references "${ref}" ("id") on update cascade on delete cascade;`;
}

/** Groups, splits, settlements, daily split counters and tickets, referral redemptions. */
export class Migration20261206003000_splits_referrals extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "groups" (${base}, "name" varchar(255) not null, "created_by_id" uuid not null, constraint "groups_pkey" primary key ("id"));`);
    this.addSql(`create table "group_members" (${base}, "group_id" uuid not null, "user_id" uuid not null, constraint "group_members_pkey" primary key ("id"));`);
    this.addSql('alter table "group_members" add constraint "group_members_group_id_user_id_unique" unique ("group_id", "user_id");');
    this.addSql(`create table "splits" (${base}, "group_id" uuid null, "created_by_id" uuid not null, "payer_id" uuid not null, "paise" int not null, "note" varchar(255) null, constraint "splits_pkey" primary key ("id"));`);
    this.addSql(`create table "split_shares" (${base}, "split_id" uuid not null, "user_id" uuid not null, "paise" int not null, constraint "split_shares_pkey" primary key ("id"));`);
    this.addSql('alter table "split_shares" add constraint "split_shares_split_id_user_id_unique" unique ("split_id", "user_id");');
    this.addSql(`create table "settlements" (${base}, "user_id" uuid not null, "with_user_id" uuid not null, "paise" int not null, "direction" text check ("direction" in ('paid', 'received')) not null, constraint "settlements_pkey" primary key ("id"));`);
    this.addSql(`create table "split_counters" (${base}, "user_id" uuid not null, "day" varchar(10) not null, "count" int not null default 0, constraint "split_counters_pkey" primary key ("id"));`);
    this.addSql('alter table "split_counters" add constraint "split_counters_user_id_day_unique" unique ("user_id", "day");');
    this.addSql(`create table "split_tickets" (${base}, "user_id" uuid not null, "day" varchar(10) not null, "issued_at" timestamptz not null, "used_at" timestamptz null, constraint "split_tickets_pkey" primary key ("id"));`);
    this.addSql(`create table "referral_redemptions" (${base}, "new_user_id" uuid not null, "referrer_id" uuid not null, constraint "referral_redemptions_pkey" primary key ("id"));`);
    this.addSql('alter table "referral_redemptions" add constraint "referral_redemptions_new_user_id_unique" unique ("new_user_id");');

    for (const [t, c, r] of [
      ['groups', 'created_by_id', 'users'],
      ['group_members', 'group_id', 'groups'],
      ['group_members', 'user_id', 'users'],
      ['splits', 'group_id', 'groups'],
      ['splits', 'created_by_id', 'users'],
      ['splits', 'payer_id', 'users'],
      ['split_shares', 'split_id', 'splits'],
      ['split_shares', 'user_id', 'users'],
      ['settlements', 'user_id', 'users'],
      ['settlements', 'with_user_id', 'users'],
      ['split_counters', 'user_id', 'users'],
      ['split_tickets', 'user_id', 'users'],
      ['referral_redemptions', 'new_user_id', 'users'],
      ['referral_redemptions', 'referrer_id', 'users'],
    ] as const) {
      this.addSql(fk(t, c, r));
    }
  }

  override async down(): Promise<void> {
    for (const t of ['referral_redemptions', 'split_tickets', 'split_counters', 'settlements', 'split_shares', 'splits', 'group_members', 'groups']) {
      this.addSql(`drop table if exists "${t}" cascade;`);
    }
  }
}

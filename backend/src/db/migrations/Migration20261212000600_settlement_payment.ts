import { Migration } from '@mikro-orm/migrations';

/** Settle up with a payment: the day it happened (IST), a note, and soft delete. */
export class Migration20261212000600_settlement_payment extends Migration {
  override async up(): Promise<void> {
    this.addSql(
      `alter table "settlements" add column "occurred_on" date not null default ((now() at time zone 'Asia/Kolkata')::date), add column "note" varchar(200) null, add column "deleted_at" timestamptz null, add column "deleted_by_id" uuid null;`,
    );
    // Existing rows: the day they were created (IST); the default only serves new rows.
    this.addSql(`update "settlements" set "occurred_on" = ("created_at" at time zone 'Asia/Kolkata')::date;`);
    this.addSql(
      'alter table "settlements" add constraint "settlements_deleted_by_id_foreign" foreign key ("deleted_by_id") references "users" ("id") on update cascade on delete set null;',
    );
    this.addSql('create index "settlements_deleted_by_id_index" on "settlements" ("deleted_by_id");');
    this.addSql(
      'create index "settlements_group_id_occurred_on_created_at_index" on "settlements" ("group_id", "occurred_on" desc, "created_at" desc);',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop index if exists "settlements_group_id_occurred_on_created_at_index";');
    this.addSql('alter table "settlements" drop constraint if exists "settlements_deleted_by_id_foreign";');
    this.addSql('alter table "settlements" drop column "occurred_on", drop column "note", drop column "deleted_at", drop column "deleted_by_id";');
  }
}

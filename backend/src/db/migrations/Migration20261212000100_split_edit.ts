import { Migration } from '@mikro-orm/migrations';

/** Split date (IST calendar day), edit and soft delete; longer notes. */
export class Migration20261212000100_split_edit extends Migration {
  override async up(): Promise<void> {
    this.addSql(
      `alter table "splits" add column "occurred_on" date not null default ((now() at time zone 'Asia/Kolkata')::date), add column "updated_by_id" uuid null, add column "deleted_at" timestamptz null, add column "deleted_by_id" uuid null;`,
    );
    // Existing rows: the day they were created (IST); the default only serves new rows.
    this.addSql(`update "splits" set "occurred_on" = ("created_at" at time zone 'Asia/Kolkata')::date;`);
    this.addSql('alter table "splits" alter column "note" type varchar(1000) using ("note"::varchar(1000));');
    this.addSql(
      'alter table "splits" add constraint "splits_updated_by_id_foreign" foreign key ("updated_by_id") references "users" ("id") on update cascade on delete set null;',
    );
    this.addSql(
      'alter table "splits" add constraint "splits_deleted_by_id_foreign" foreign key ("deleted_by_id") references "users" ("id") on update cascade on delete set null;',
    );
    this.addSql('create index "splits_updated_by_id_index" on "splits" ("updated_by_id");');
    this.addSql('create index "splits_deleted_by_id_index" on "splits" ("deleted_by_id");');
    this.addSql(
      'create index "splits_group_id_occurred_on_created_at_index" on "splits" ("group_id", "occurred_on" desc, "created_at" desc);',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop index if exists "splits_group_id_occurred_on_created_at_index";');
    this.addSql('alter table "splits" drop constraint if exists "splits_updated_by_id_foreign";');
    this.addSql('alter table "splits" drop constraint if exists "splits_deleted_by_id_foreign";');
    this.addSql('alter table "splits" drop column "occurred_on", drop column "updated_by_id", drop column "deleted_at", drop column "deleted_by_id";');
    this.addSql('alter table "splits" alter column "note" type varchar(255) using (left("note", 255)::varchar(255));');
  }
}

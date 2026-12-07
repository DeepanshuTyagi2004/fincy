import { Migration } from '@mikro-orm/migrations';

/** Banks users ask Fincy to support: the typed name and its normalised key. */
export class Migration20261207000100_bank_requests extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "bank_requests" (
  "id" uuid not null,
  "created_at" timestamptz not null,
  "updated_at" timestamptz not null,
  "user_id" uuid not null,
  "bank_name" varchar(80) not null,
  "bank_key" varchar(80) not null,
  constraint "bank_requests_pkey" primary key ("id"));`);
    this.addSql('create index "bank_requests_bank_key_index" on "bank_requests" ("bank_key");');
    this.addSql(
      'alter table "bank_requests" add constraint "bank_requests_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop table if exists "bank_requests" cascade;');
  }
}

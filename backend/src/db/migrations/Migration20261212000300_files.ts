import { Migration } from '@mikro-orm/migrations';

/**
 * Private photos. `group_id` / `split_id` say what a file is attached to (both null = just uploaded).
 * Deleting a group or split sets them to null (never cascades), so the purge job still finds the blob.
 */
export class Migration20261212000300_files extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "files" (
      "id" uuid not null,
      "created_at" timestamptz not null,
      "updated_at" timestamptz not null,
      "owner_id" uuid not null,
      "kind" text check ("kind" in ('group_photo', 'split_photo')) not null,
      "storage_key" varchar(255) not null,
      "content_type" varchar(255) not null,
      "bytes" int not null,
      "group_id" uuid null,
      "split_id" uuid null,
      constraint "files_pkey" primary key ("id")
    );`);
    this.addSql('create index "files_owner_id_index" on "files" ("owner_id");');
    this.addSql('create index "files_group_id_index" on "files" ("group_id");');
    this.addSql('create index "files_split_id_index" on "files" ("split_id");');
    this.addSql('alter table "files" add constraint "files_owner_id_foreign" foreign key ("owner_id") references "users" ("id") on update cascade on delete cascade;');
    this.addSql('alter table "files" add constraint "files_group_id_foreign" foreign key ("group_id") references "groups" ("id") on update cascade on delete set null;');
    this.addSql('alter table "files" add constraint "files_split_id_foreign" foreign key ("split_id") references "splits" ("id") on update cascade on delete set null;');
  }

  override async down(): Promise<void> {
    this.addSql('drop table "files";');
  }
}

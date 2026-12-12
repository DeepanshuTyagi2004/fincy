import { Migration } from '@mikro-orm/migrations';

/** Group photo, soft delete, and members who left (history stays, re-adding clears `left_at`). */
export class Migration20261212000200_group_manage extends Migration {
  override async up(): Promise<void> {
    this.addSql('alter table "groups" add column "photo_file_id" uuid null, add column "deleted_at" timestamptz null;');
    this.addSql('alter table "group_members" add column "left_at" timestamptz null;');
  }

  override async down(): Promise<void> {
    this.addSql('alter table "group_members" drop column "left_at";');
    this.addSql('alter table "groups" drop column "photo_file_id", drop column "deleted_at";');
  }
}

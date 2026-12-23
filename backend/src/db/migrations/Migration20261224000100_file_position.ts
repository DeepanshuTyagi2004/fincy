import { Migration } from '@mikro-orm/migrations';

/** The order of a split's photos, as its form sent them. Older rows all hold 0, so they keep their upload order. */
export class Migration20261224000100_file_position extends Migration {
  override up(): void {
    this.addSql('alter table "files" add column "position" int not null default 0;');
  }

  override down(): void {
    this.addSql('alter table "files" drop column "position";');
  }
}

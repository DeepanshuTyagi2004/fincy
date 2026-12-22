import { Migration } from '@mikro-orm/migrations';

/** One settle-up divided over groups: its rows share `settle_up_id`. */
export class Migration20261223000200_settle_up extends Migration {
  override async up(): Promise<void> {
    this.addSql('alter table "settlements" add column "settle_up_id" uuid null;');
    this.addSql('create index "settlements_settle_up_id_index" on "settlements" ("settle_up_id");');
  }

  override async down(): Promise<void> {
    // Dropping the column drops its index.
    this.addSql('alter table "settlements" drop column "settle_up_id";');
  }
}

import { Migration } from '@mikro-orm/migrations';

/** Optional group on a settlement, so group balances net it too. */
export class Migration20261206003100_settlement_group extends Migration {
  override async up(): Promise<void> {
    this.addSql('alter table "settlements" add column "group_id" uuid null;');
    this.addSql(
      'alter table "settlements" add constraint "settlements_group_id_foreign" foreign key ("group_id") references "groups" ("id") on update cascade on delete cascade;',
    );
  }

  override async down(): Promise<void> {
    this.addSql('alter table "settlements" drop column "group_id";');
  }
}

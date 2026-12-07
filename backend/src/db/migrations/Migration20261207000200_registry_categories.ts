import { Migration } from '@mikro-orm/migrations';

const BASE = `'food', 'groceries', 'transport', 'fuel', 'shopping', 'rent', 'utilities', 'subscriptions', 'entertainment', 'travel', 'personal_transfer'`;

/** Adds the health and investments registry categories. */
export class Migration20261207000200_registry_categories extends Migration {
  override async up(): Promise<void> {
    this.addSql('alter table "registry_votes" drop constraint if exists "registry_votes_category_check";');
    this.addSql(
      `alter table "registry_votes" add constraint "registry_votes_category_check" check ("category" in (${BASE}, 'health', 'investments', 'other'));`,
    );
  }

  override async down(): Promise<void> {
    this.addSql('delete from "registry_votes" where "category" in (\'health\', \'investments\');');
    this.addSql('alter table "registry_votes" drop constraint if exists "registry_votes_category_check";');
    this.addSql(
      `alter table "registry_votes" add constraint "registry_votes_category_check" check ("category" in (${BASE}, 'other'));`,
    );
  }
}

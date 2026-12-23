import { Migration } from '@mikro-orm/migrations';

const BASE = `'food', 'groceries', 'transport', 'fuel', 'shopping', 'rent', 'utilities', 'subscriptions', 'entertainment', 'travel', 'personal_transfer'`;

/** Removes the health registry category: medical categories are never shared (decision #20). */
export class Migration20261223000200_registry_no_health extends Migration {
  override async up(): Promise<void> {
    this.addSql('delete from "registry_votes" where "category" = \'health\';');
    this.addSql('alter table "registry_votes" drop constraint if exists "registry_votes_category_check";');
    this.addSql(
      `alter table "registry_votes" add constraint "registry_votes_category_check" check ("category" in (${BASE}, 'investments', 'other'));`,
    );
  }

  override async down(): Promise<void> {
    this.addSql('alter table "registry_votes" drop constraint if exists "registry_votes_category_check";');
    this.addSql(
      `alter table "registry_votes" add constraint "registry_votes_category_check" check ("category" in (${BASE}, 'health', 'investments', 'other'));`,
    );
  }
}

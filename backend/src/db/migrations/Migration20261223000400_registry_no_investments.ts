import { Migration } from '@mikro-orm/migrations';

const BASE = `'food', 'groceries', 'transport', 'fuel', 'shopping', 'rent', 'utilities', 'subscriptions', 'entertainment', 'travel', 'personal_transfer'`;

/** Removes the investments registry category: what it says about a person's finances is never shared (decision #213). */
export class Migration20261223000400_registry_no_investments extends Migration {
  override async up(): Promise<void> {
    this.addSql('delete from "registry_votes" where "category" = \'investments\';');
    this.addSql('alter table "registry_votes" drop constraint if exists "registry_votes_category_check";');
    this.addSql(`alter table "registry_votes" add constraint "registry_votes_category_check" check ("category" in (${BASE}, 'other'));`);
  }

  override async down(): Promise<void> {
    this.addSql('alter table "registry_votes" drop constraint if exists "registry_votes_category_check";');
    this.addSql(
      `alter table "registry_votes" add constraint "registry_votes_category_check" check ("category" in (${BASE}, 'investments', 'other'));`,
    );
  }
}

import { Migration } from '@mikro-orm/migrations';

/** One group per form: a retry of `POST /groups` after a lost reply finds the group it made. */
export class Migration20261225000100_group_client_id extends Migration {
  override up(): void {
    this.addSql('alter table "groups" add column "client_id" uuid null;');
    this.addSql('alter table "groups" add constraint "groups_created_by_id_client_id_unique" unique ("created_by_id", "client_id");');
  }

  override down(): void {
    this.addSql('alter table "groups" drop column "client_id";');
  }
}

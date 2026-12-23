import { Migration } from '@mikro-orm/migrations';

/** One save per form: the app's id for a split or settle-up, unique per creator. */
export class Migration20261223000100_client_id extends Migration {
  override async up(): Promise<void> {
    this.addSql('alter table "splits" add column "client_id" uuid null, add column "client_hash" varchar(64) null;');
    this.addSql('alter table "splits" add constraint "splits_created_by_id_client_id_unique" unique ("created_by_id", "client_id");');
    this.addSql('alter table "settlements" add column "client_id" uuid null, add column "client_hash" varchar(64) null;');
    this.addSql('alter table "settlements" add constraint "settlements_user_id_client_id_unique" unique ("user_id", "client_id");');
  }

  override async down(): Promise<void> {
    // Dropping the columns drops their unique constraints.
    this.addSql('alter table "splits" drop column "client_id", drop column "client_hash";');
    this.addSql('alter table "settlements" drop column "client_id", drop column "client_hash";');
  }
}

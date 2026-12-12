import { Migration } from '@mikro-orm/migrations';

/**
 * FCM registration tokens (one per user and device, and each token on one account only) and the
 * per-user switch for split notifications.
 */
export class Migration20261212000500_push extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "push_tokens" (
      "id" uuid not null,
      "created_at" timestamptz not null,
      "updated_at" timestamptz not null,
      "user_id" uuid not null,
      "device_id" varchar(255) not null,
      "token" text not null,
      "platform" text check ("platform" in ('android', 'ios')) not null,
      constraint "push_tokens_pkey" primary key ("id")
    );`);
    this.addSql('alter table "push_tokens" add constraint "push_tokens_token_unique" unique ("token");');
    this.addSql('alter table "push_tokens" add constraint "push_tokens_user_id_device_id_unique" unique ("user_id", "device_id");');
    this.addSql('alter table "push_tokens" add constraint "push_tokens_user_id_foreign" foreign key ("user_id") references "users" ("id") on update cascade on delete cascade;');
    this.addSql('alter table "users" add column "split_push" boolean not null default true;');
  }

  override async down(): Promise<void> {
    this.addSql('alter table "users" drop column "split_push";');
    this.addSql('drop table "push_tokens";');
  }
}

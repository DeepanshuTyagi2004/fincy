import { Migration } from '@mikro-orm/migrations';

/** Invite codes that let a Fincy user join a group. */
export class Migration20261206005000_group_invites extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "group_invites" ("id" uuid not null, "created_at" timestamptz not null, "updated_at" timestamptz not null, "group_id" uuid not null, "created_by_id" uuid not null, "code" varchar(8) not null, "expires_at" timestamptz not null, "revoked_at" timestamptz null, "join_count" int not null default 0, constraint "group_invites_pkey" primary key ("id"));`);
    this.addSql('alter table "group_invites" add constraint "group_invites_code_unique" unique ("code");');
    this.addSql('alter table "group_invites" add constraint "group_invites_group_id_foreign" foreign key ("group_id") references "groups" ("id") on update cascade on delete cascade;');
    this.addSql('alter table "group_invites" add constraint "group_invites_created_by_id_foreign" foreign key ("created_by_id") references "users" ("id") on update cascade on delete cascade;');
  }

  override async down(): Promise<void> {
    this.addSql('drop table if exists "group_invites" cascade;');
  }
}

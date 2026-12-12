import { Migration } from '@mikro-orm/migrations';

/**
 * Invites by user id: to a group (`group_id` set) or a one-to-one connection request (`group_id` null).
 * One pending invite per group and person, and one pending connection request per pair (either direction).
 * `connections` holds each accepted pair once, ordered so `user_a < user_b`.
 */
export class Migration20261212000400_member_invites extends Migration {
  override async up(): Promise<void> {
    this.addSql(`create table "group_member_invites" (
      "id" uuid not null,
      "created_at" timestamptz not null,
      "updated_at" timestamptz not null,
      "group_id" uuid null,
      "inviter_id" uuid not null,
      "invitee_id" uuid not null,
      "status" text check ("status" in ('pending', 'accepted', 'rejected', 'cancelled')) not null,
      "responded_at" timestamptz null,
      constraint "group_member_invites_pkey" primary key ("id")
    );`);
    this.addSql('create index "group_member_invites_group_id_index" on "group_member_invites" ("group_id");');
    this.addSql('create index "group_member_invites_inviter_id_index" on "group_member_invites" ("inviter_id");');
    this.addSql('create index "group_member_invites_invitee_id_index" on "group_member_invites" ("invitee_id");');
    this.addSql('alter table "group_member_invites" add constraint "group_member_invites_group_id_foreign" foreign key ("group_id") references "groups" ("id") on update cascade on delete cascade;');
    this.addSql('alter table "group_member_invites" add constraint "group_member_invites_inviter_id_foreign" foreign key ("inviter_id") references "users" ("id") on update cascade on delete cascade;');
    this.addSql('alter table "group_member_invites" add constraint "group_member_invites_invitee_id_foreign" foreign key ("invitee_id") references "users" ("id") on update cascade on delete cascade;');
    this.addSql(`create unique index "group_member_invites_pending_group_index" on "group_member_invites" ("group_id", "invitee_id") where "status" = 'pending' and "group_id" is not null;`);
    this.addSql(`create unique index "group_member_invites_pending_pair_index" on "group_member_invites" (least("inviter_id", "invitee_id"), greatest("inviter_id", "invitee_id")) where "status" = 'pending' and "group_id" is null;`);

    this.addSql(`create table "connections" (
      "id" uuid not null,
      "created_at" timestamptz not null,
      "updated_at" timestamptz not null,
      "user_a_id" uuid not null,
      "user_b_id" uuid not null,
      constraint "connections_pkey" primary key ("id"),
      constraint "connections_ordered_check" check ("user_a_id" < "user_b_id")
    );`);
    this.addSql('alter table "connections" add constraint "connections_user_a_id_user_b_id_unique" unique ("user_a_id", "user_b_id");');
    this.addSql('create index "connections_user_b_id_index" on "connections" ("user_b_id");');
    this.addSql('alter table "connections" add constraint "connections_user_a_id_foreign" foreign key ("user_a_id") references "users" ("id") on update cascade on delete cascade;');
    this.addSql('alter table "connections" add constraint "connections_user_b_id_foreign" foreign key ("user_b_id") references "users" ("id") on update cascade on delete cascade;');
  }

  override async down(): Promise<void> {
    this.addSql('drop table "connections";');
    this.addSql('drop table "group_member_invites";');
  }
}

import { Migration } from '@mikro-orm/migrations';

/** Shared counters for the PostgreSQL-backed rate limiter. */
export class Migration20261206000100_rate_limits extends Migration {
  override async up(): Promise<void> {
    this.addSql(
      'create table "rate_limits" ("key" varchar(255) not null, "points" int not null default 0, "expire" bigint null, constraint "rate_limits_pkey" primary key ("key"));',
    );
  }

  override async down(): Promise<void> {
    this.addSql('drop table if exists "rate_limits" cascade;');
  }
}

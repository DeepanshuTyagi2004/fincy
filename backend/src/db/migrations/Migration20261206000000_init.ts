import { Migration } from '@mikro-orm/migrations';

/** Baseline: extensions that later migrations rely on. */
export class Migration20261206000000_init extends Migration {
  override async up(): Promise<void> {
    this.addSql('create extension if not exists "pgcrypto";');
  }

  override async down(): Promise<void> {
    this.addSql('drop extension if exists "pgcrypto";');
  }
}

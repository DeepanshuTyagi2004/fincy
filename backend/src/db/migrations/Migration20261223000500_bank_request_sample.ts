import { Migration } from '@mikro-orm/migrations';

/** Optional masked bank message and sender code on a bank request. */
export class Migration20261223000500_bank_request_sample extends Migration {
  override up(): void {
    this.addSql('alter table "bank_requests" add column "sample" varchar(500) null, add column "sender" varchar(12) null;');
  }

  override down(): void {
    this.addSql('alter table "bank_requests" drop column "sample", drop column "sender";');
  }
}

import { Migration20261206000000_init } from './Migration20261206000000_init.js';
import { Migration20261206000100_rate_limits } from './Migration20261206000100_rate_limits.js';
import { Migration20261206000500_users_devices } from './Migration20261206000500_users_devices.js';
import { Migration20261206001000_auth } from './Migration20261206001000_auth.js';
import { Migration20261206002000_billing } from './Migration20261206002000_billing.js';
import { Migration20261206003000_splits_referrals } from './Migration20261206003000_splits_referrals.js';
import { Migration20261206003100_settlement_group } from './Migration20261206003100_settlement_group.js';
import { Migration20261206004000_registry_votes } from './Migration20261206004000_registry_votes.js';
import { Migration20261206005000_group_invites } from './Migration20261206005000_group_invites.js';
import { Migration20261206006000_fk_indexes } from './Migration20261206006000_fk_indexes.js';
import { Migration20261206007000_referral_referee_hash } from './Migration20261206007000_referral_referee_hash.js';
import { Migration20261207000100_bank_requests } from './Migration20261207000100_bank_requests.js';
import { Migration20261207000200_registry_categories } from './Migration20261207000200_registry_categories.js';
import { Migration20261209000100_comp_grants } from './Migration20261209000100_comp_grants.js';
import { Migration20261212000100_split_edit } from './Migration20261212000100_split_edit.js';
import { Migration20261212000200_group_manage } from './Migration20261212000200_group_manage.js';
import { Migration20261212000300_files } from './Migration20261212000300_files.js';
import { Migration20261212000400_member_invites } from './Migration20261212000400_member_invites.js';
import { Migration20261212000500_push } from './Migration20261212000500_push.js';
import { Migration20261212000600_settlement_payment } from './Migration20261212000600_settlement_payment.js';
import { Migration20261223000100_client_id } from './Migration20261223000100_client_id.js';
import { Migration20261223000200_registry_no_health } from './Migration20261223000200_registry_no_health.js';
import { Migration20261223000300_settle_up } from './Migration20261223000300_settle_up.js';
import { Migration20261223000400_registry_no_investments } from './Migration20261223000400_registry_no_investments.js';
import { Migration20261223000500_bank_request_sample } from './Migration20261223000500_bank_request_sample.js';
import { Migration20261224000100_file_position } from './Migration20261224000100_file_position.js';
import { Migration20261225000100_group_client_id } from './Migration20261225000100_group_client_id.js';

/**
 * Explicit list (no glob), so it works the same under tsx, vitest and the
 * compiled `dist/`. Add new migrations here, oldest first.
 */
export const migrationsList = [
  { name: 'Migration20261206000000_init', class: Migration20261206000000_init },
  { name: 'Migration20261206000100_rate_limits', class: Migration20261206000100_rate_limits },
  { name: 'Migration20261206000500_users_devices', class: Migration20261206000500_users_devices },
  { name: 'Migration20261206001000_auth', class: Migration20261206001000_auth },
  { name: 'Migration20261206002000_billing', class: Migration20261206002000_billing },
  { name: 'Migration20261206003000_splits_referrals', class: Migration20261206003000_splits_referrals },
  { name: 'Migration20261206003100_settlement_group', class: Migration20261206003100_settlement_group },
  { name: 'Migration20261206004000_registry_votes', class: Migration20261206004000_registry_votes },
  { name: 'Migration20261206005000_group_invites', class: Migration20261206005000_group_invites },
  { name: 'Migration20261206006000_fk_indexes', class: Migration20261206006000_fk_indexes },
  { name: 'Migration20261206007000_referral_referee_hash', class: Migration20261206007000_referral_referee_hash },
  { name: 'Migration20261207000100_bank_requests', class: Migration20261207000100_bank_requests },
  { name: 'Migration20261207000200_registry_categories', class: Migration20261207000200_registry_categories },
  { name: 'Migration20261209000100_comp_grants', class: Migration20261209000100_comp_grants },
  { name: 'Migration20261212000100_split_edit', class: Migration20261212000100_split_edit },
  { name: 'Migration20261212000200_group_manage', class: Migration20261212000200_group_manage },
  { name: 'Migration20261212000300_files', class: Migration20261212000300_files },
  { name: 'Migration20261212000400_member_invites', class: Migration20261212000400_member_invites },
  { name: 'Migration20261212000500_push', class: Migration20261212000500_push },
  { name: 'Migration20261212000600_settlement_payment', class: Migration20261212000600_settlement_payment },
  { name: 'Migration20261223000100_client_id', class: Migration20261223000100_client_id },
  { name: 'Migration20261223000200_registry_no_health', class: Migration20261223000200_registry_no_health },
  { name: 'Migration20261223000300_settle_up', class: Migration20261223000300_settle_up },
  { name: 'Migration20261223000400_registry_no_investments', class: Migration20261223000400_registry_no_investments },
  { name: 'Migration20261223000500_bank_request_sample', class: Migration20261223000500_bank_request_sample },
  { name: 'Migration20261224000100_file_position', class: Migration20261224000100_file_position },
  { name: 'Migration20261225000100_group_client_id', class: Migration20261225000100_group_client_id },
];

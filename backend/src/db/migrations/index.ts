import { Migration20261206000000_init } from './Migration20261206000000_init.js';
import { Migration20261206000100_rate_limits } from './Migration20261206000100_rate_limits.js';
import { Migration20261206000500_users_devices } from './Migration20261206000500_users_devices.js';

import { Migration20261206001000_auth } from './Migration20261206001000_auth.js';

/**
 * Explicit list (no glob), so it works the same under tsx, vitest and the
 * compiled `dist/`. Add new migrations here, oldest first.
 */
export const migrationsList = [
  { name: 'Migration20261206000000_init', class: Migration20261206000000_init },
  { name: 'Migration20261206000100_rate_limits', class: Migration20261206000100_rate_limits },
  { name: 'Migration20261206000500_users_devices', class: Migration20261206000500_users_devices },
  { name: 'Migration20261206001000_auth', class: Migration20261206001000_auth },
];

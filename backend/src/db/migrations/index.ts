import { Migration20261206000000_init } from './Migration20261206000000_init.js';
import { Migration20261206000100_rate_limits } from './Migration20261206000100_rate_limits.js';

/**
 * Explicit list (no glob), so it works the same under tsx, vitest and the
 * compiled `dist/`. Add new migrations here, oldest first.
 */
export const migrationsList = [
  { name: 'Migration20261206000000_init', class: Migration20261206000000_init },
  { name: 'Migration20261206000100_rate_limits', class: Migration20261206000100_rate_limits },
];

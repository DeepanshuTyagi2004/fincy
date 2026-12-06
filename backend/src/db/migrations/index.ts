import { Migration20261206000000_init } from './Migration20261206000000_init.js';

/**
 * Explicit list (no glob), so it works the same under tsx, vitest and the
 * compiled `dist/`. Add new migrations here, oldest first.
 */
export const migrationsList = [
  { name: 'Migration20261206000000_init', class: Migration20261206000000_init },
];

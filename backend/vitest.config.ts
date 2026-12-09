import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    include: ['test/**/*.test.ts'],
    testTimeout: 20_000,
    hookTimeout: 30_000,
    // Each test file creates its own database, so files can run in parallel.
    coverage: {
      provider: 'v8',
      include: ['src/**/*.ts'],
      // Only SDK construction and raw SDK calls (network); every decision they feed is in tested modules.
      // Process wiring only (signals, listen). All logic lives in src/bootstrap.ts.
      // src/cli/: process wiring for CLI scripts (argv, exit code). All logic lives in the modules they call.
      exclude: ['src/server.ts', 'src/cli/**', 'src/modules/billing/adapters/**'],
      reporter: ['text', 'lcov'],
      thresholds: { lines: 100, functions: 100, branches: 100, statements: 100 },
    },
  },
});

// Process wiring only: `npm run comp:grant` / `comp:revoke`. All logic is in src/modules/billing/comp.ts.
import { loadConfig } from '../config.js';
import { runCompCli } from '../modules/billing/comp.js';

process.exitCode = await runCompCli(process.argv.slice(2), {
  config: loadConfig(),
  now: () => new Date(),
  out: (line) => console.log(line),
  err: (line) => console.error(line),
});

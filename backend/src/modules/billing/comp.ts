import { userInfo } from 'node:os';
import { parseArgs } from 'node:util';
import type { EntityManager } from '@mikro-orm/postgresql';
import type { Config } from '../../config.js';
import { migrate } from '../../db/migrate.js';
import { createOrm } from '../../db/orm.js';
import { UserSchema } from '../users/user.entity.js';
import { CompGrantSchema, EntitlementEventSchema, EntitlementSchema } from './billing.entity.js';
import { entitlementsView, lockUser, PREMIUM, type EntitlementsView } from './entitlements.js';
import type { EntitlementState } from './states.js';

/**
 * Complimentary Premium (DECISIONS #113): a support action run from the CLI
 * (`npm run comp:grant` / `comp:revoke`), never an HTTP route and never a
 * client switch. Each grant is a `comp_grants` row; the user's `comp`
 * entitlement row follows the longest running grant, and every change writes an
 * `entitlement_events` row with actor `support`. Premium is the best of the
 * user's entitlement rows, so a comp grant and a store purchase merge.
 */

/** `valid_until` of an open-ended grant: entitlement checks and the token need a date. */
export const COMP_OPEN_ENDED_UNTIL = new Date('9999-12-31T00:00:00.000Z');

const IST_OFFSET_MS = 5.5 * 3_600_000;
const DAY_MS = 86_400_000;

export class CompError extends Error {}

export interface CompResult {
  userId: string;
  entitlement: EntitlementsView;
}

/** End of `YYYY-MM-DD` in India (IST, UTC+05:30), as a UTC instant: the grant lasts through that day. */
export function endOfIstDay(date: string): Date {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(date);
  if (match === null) throw new CompError('--until must be YYYY-MM-DD');
  const [year, month, day] = [Number(match[1]), Number(match[2]), Number(match[3])];
  const midnightUtc = Date.UTC(year, month - 1, day);
  const parsed = new Date(midnightUtc);
  if (parsed.getUTCFullYear() !== year || parsed.getUTCMonth() !== month - 1 || parsed.getUTCDate() !== day) {
    throw new CompError('--until is not a real date');
  }
  return new Date(midnightUtc + DAY_MS - IST_OFFSET_MS);
}

function writeSupportEvent(em: EntityManager, userId: string, from: string, to: string, reason: string): void {
  em.create(EntitlementEventSchema, { userId, purchaseId: null, fromState: from, toState: to, reason, actor: 'support' } as never);
}

/** Grants not revoked and not yet ended at `now`. */
function runningGrants(em: EntityManager, userId: string, now: Date) {
  return em.find(CompGrantSchema, { user: userId, revokedAt: null, $or: [{ endsAt: null }, { endsAt: { $gt: now } }] });
}

/** Points the user's `comp` entitlement row at their longest running grant, or marks it revoked when none runs. */
async function syncCompEntitlement(em: EntityManager, userId: string, now: Date, reason: string): Promise<void> {
  const running = await runningGrants(em, userId, now);
  const ends = running.map((g) => (g.endsAt instanceof Date ? g.endsAt : COMP_OPEN_ENDED_UNTIL));
  const state: EntitlementState = ends.length > 0 ? 'active' : 'revoked';
  const validUntil = ends.length > 0 ? new Date(Math.max(...ends.map((d) => d.getTime()))) : now;

  const row = await em.findOne(EntitlementSchema, { user: userId, entitlement: PREMIUM, source: 'comp' });
  const from = row?.state ?? 'none';
  if (row === null) {
    em.create(EntitlementSchema, { user: userId, entitlement: PREMIUM, source: 'comp', state, validUntil } as never);
  } else {
    row.state = state;
    row.validUntil = validUntil;
  }
  writeSupportEvent(em, userId, from, state, reason);
}

/** Grants complimentary Premium until `endsAt` (null: open-ended). */
export async function grantComp(
  em: EntityManager,
  input: { userId: string; endsAt: Date | null; reason: string; grantedBy: string },
  now: Date,
): Promise<EntitlementsView> {
  if (input.endsAt !== null && input.endsAt.getTime() <= now.getTime()) throw new CompError('--until must be in the future');
  await em.transactional(async (tem) => {
    await lockUser(tem, input.userId);
    tem.create(CompGrantSchema, {
      user: input.userId,
      grantedBy: input.grantedBy,
      reason: input.reason,
      startsAt: now,
      endsAt: input.endsAt,
    } as never);
    await tem.flush();
    await syncCompEntitlement(tem, input.userId, now, 'comp_grant');
  });
  return entitlementsView(em.fork(), input.userId, now);
}

/** Ends every running comp grant of the user at once. */
export async function revokeComp(em: EntityManager, userId: string, now: Date): Promise<EntitlementsView> {
  await em.transactional(async (tem) => {
    await lockUser(tem, userId);
    const grants = await runningGrants(tem, userId, now);
    if (grants.length === 0) throw new CompError('the user has no running comp grant');
    for (const grant of grants) grant.revokedAt = now;
    await tem.flush();
    await syncCompEntitlement(tem, userId, now, 'comp_revoke');
  });
  return entitlementsView(em.fork(), userId, now);
}

const E164 = /^\+[1-9]\d{6,14}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** The live (not deleted) account named by `--phone` or `--user`. */
async function findUser(em: EntityManager, phone: string | undefined, user: string | undefined): Promise<string> {
  if ((phone === undefined) === (user === undefined)) throw new CompError('give exactly one of --phone or --user');
  if (phone !== undefined && !E164.test(phone)) throw new CompError('--phone must be E.164, for example +919876543210');
  if (user !== undefined && !UUID.test(user)) throw new CompError('--user must be a user id (uuid)');
  const where = phone !== undefined ? { phoneE164: phone } : { id: user };
  const row = await em.findOne(UserSchema, { ...where, deletedAt: null } as never);
  if (row === null) throw new CompError('no live account matches');
  return row.id;
}

export const COMP_USAGE = `usage:
  comp:grant  -- (--phone <E.164> | --user <id>) [--until YYYY-MM-DD] --reason "<text>" [--by <name>]
  comp:revoke -- (--phone <E.164> | --user <id>)`;

interface CompFlags {
  phone?: string;
  user?: string;
  until?: string;
  reason?: string;
  by?: string;
}

interface CompCommand {
  command: 'grant' | 'revoke';
  flags: CompFlags;
}

/** Parses `grant|revoke` and its flags; a string is the usage problem. */
function parseCompArgs(argv: string[]): CompCommand | string {
  let positionals: string[];
  let flags: CompFlags;
  try {
    const parsed = parseArgs({
      args: argv,
      allowPositionals: true,
      options: {
        phone: { type: 'string' },
        user: { type: 'string' },
        until: { type: 'string' },
        reason: { type: 'string' },
        by: { type: 'string' },
      },
    });
    positionals = parsed.positionals;
    flags = parsed.values;
  } catch (e) {
    return (e as Error).message;
  }
  const command = positionals.join(' ');
  if (command === 'revoke') {
    const grantOnly = flags.until !== undefined || flags.reason !== undefined || flags.by !== undefined;
    return grantOnly ? '--until, --reason and --by only apply to grant' : { command, flags };
  }
  if (command !== 'grant') return 'first argument must be grant or revoke';
  const reason = flags.reason?.trim() ?? '';
  if (reason === '') return '--reason is required';
  if (reason.length > 500) return '--reason must be at most 500 characters';
  return { command, flags: { ...flags, reason } };
}

export interface CompCliDeps {
  config: Pick<Config, 'DATABASE_URL'>;
  now: () => Date;
  out: (line: string) => void;
  err: (line: string) => void;
}

/**
 * The `comp` CLI: `grant` or `revoke`, then the flags in `COMP_USAGE`. Applies
 * pending migrations first, as the server does on start. Prints the user id and
 * the resulting entitlement as JSON. Returns the exit code: 0 done, 1 refused,
 * 2 bad usage.
 */
export async function runCompCli(argv: string[], deps: CompCliDeps): Promise<number> {
  const parsed = parseCompArgs(argv);
  if (typeof parsed === 'string') {
    deps.err(`error: ${parsed}\n${COMP_USAGE}`);
    return 2;
  }
  const { command, flags } = parsed;
  const now = deps.now();
  const orm = await createOrm(deps.config);
  try {
    await migrate(orm);
    const em = orm.em.fork();
    const userId = await findUser(em, flags.phone, flags.user);
    const entitlement =
      command === 'grant'
        ? await grantComp(
            em,
            {
              userId,
              endsAt: flags.until === undefined ? null : endOfIstDay(flags.until),
              reason: flags.reason as string,
              grantedBy: `cli:${flags.by ?? userInfo().username}`,
            },
            now,
          )
        : await revokeComp(em, userId, now);
    deps.out(JSON.stringify({ userId, ...entitlement }, null, 2));
    return 0;
  } catch (e) {
    if (!(e instanceof CompError)) throw e;
    deps.err(`error: ${e.message}`);
    return 1;
  } finally {
    await orm.close(true);
  }
}

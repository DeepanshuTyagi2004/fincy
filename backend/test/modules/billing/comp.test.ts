import { userInfo } from 'node:os';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { COMP_OPEN_ENDED_UNTIL, endOfIstDay, runCompCli } from '../../../src/modules/billing/comp.js';
import { billingEntitlements, entitlementsView, expireLapsed } from '../../../src/modules/billing/entitlements.js';
import { cleanupDeletedAccount } from '../../../src/modules/wiring.js';
import { billingHarness, googleFixture, NOW, type BillingHarness } from '../../support/billing.js';
import { createUser } from '../../support/users.js';

let h: BillingHarness;
let n = 0;
const DAY = 86_400_000;

beforeAll(async () => {
  h = await billingHarness();
});
afterAll(() => h.close());

const em = () => h.db.orm.em.fork();
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => em().execute(query, params);

async function cli(...argv: string[]) {
  const out: string[] = [];
  const err: string[] = [];
  const code = await runCompCli(argv, {
    config: h.db.config,
    now: () => NOW,
    out: (line) => out.push(line),
    err: (line) => err.push(line),
  });
  return { code, out: out.join('\n'), err: err.join('\n'), json: out[0] === undefined ? null : JSON.parse(out[0]) };
}

async function fresh() {
  const user = await createUser(em());
  return { id: user.id, phone: user.phoneE164 as string };
}

const events = (userId: string) =>
  sql('select from_state, to_state, reason, actor, purchase_id from entitlement_events where user_id = ? order by at, created_at', [userId]);

async function buy(userId: string) {
  const token = `comp-token-${++n}`;
  h.play.subs.set(token, googleFixture('active', userId));
  const res = await request(h.app)
    .post('/v1/purchases/google')
    .set('Authorization', await h.bearer(userId))
    .send({ productId: 'premium_monthly', purchaseToken: token });
  expect(res.status).toBe(200);
}

describe('comp:grant', () => {
  it('grants open-ended Premium by phone, records the grant and a support event', async () => {
    const u = await fresh();
    const r = await cli('grant', '--phone', u.phone, '--reason', '  owner test account  ', '--by', 'tester');

    expect(r.code).toBe(0);
    expect(r.json).toEqual({
      userId: u.id,
      premium: true,
      source: 'comp',
      expiresAt: COMP_OPEN_ENDED_UNTIL.toISOString(),
      state: 'active',
    });
    const [grant] = await sql('select granted_by, reason, starts_at, ends_at, revoked_at from comp_grants where user_id = ?', [u.id]);
    expect(grant.granted_by).toBe('cli:tester');
    expect(grant.reason).toBe('owner test account');
    expect(new Date(grant.starts_at).getTime()).toBe(NOW.getTime());
    expect(grant.ends_at).toBeNull();
    expect(grant.revoked_at).toBeNull();
    expect(await events(u.id)).toEqual([
      { from_state: 'none', to_state: 'active', reason: 'comp_grant', actor: 'support', purchase_id: null },
    ]);
    expect(await billingEntitlements.isPremium(em(), u.id, NOW)).toBe(true);
  });

  it('grants by user id through the end of --until in India, by the OS user by default', async () => {
    const u = await fresh();
    const r = await cli('grant', '--user', u.id, '--until', '2027-01-31', '--reason', 'beta tester');

    expect(r.code).toBe(0);
    expect(r.json.expiresAt).toBe('2027-01-31T18:30:00.000Z');
    const [grant] = await sql('select granted_by, ends_at from comp_grants where user_id = ?', [u.id]);
    expect(grant.granted_by).toBe(`cli:${userInfo().username}`);
    expect(new Date(grant.ends_at).toISOString()).toBe('2027-01-31T18:30:00.000Z');
  });

  it('keeps the longest running grant when granted again, with an event each time', async () => {
    const u = await fresh();
    await cli('grant', '--user', u.id, '--until', '2027-03-01', '--reason', 'first');
    const r = await cli('grant', '--user', u.id, '--until', '2027-01-01', '--reason', 'shorter');

    expect(r.json.expiresAt).toBe(endOfIstDay('2027-03-01').toISOString());
    expect((await events(u.id)).map((e) => `${e.from_state}>${e.to_state}:${e.reason}`)).toEqual([
      'none>active:comp_grant',
      'active>active:comp_grant',
    ]);
  });
});

describe('comp expiry', () => {
  it('ends access after --until; the reconcile job marks the row expired', async () => {
    const u = await fresh();
    await cli('grant', '--user', u.id, '--until', '2026-12-10', '--reason', 'short trial');
    const after = new Date(endOfIstDay('2026-12-10').getTime() + 1);

    expect(await billingEntitlements.isPremium(em(), u.id, NOW)).toBe(true);
    expect(await billingEntitlements.isPremium(em(), u.id, after)).toBe(false);
    expect(await em().transactional((tem) => expireLapsed(tem, after, 'reconcile'))).toBe(1);
    expect(await entitlementsView(em(), u.id, after)).toMatchObject({ premium: false, source: 'comp', state: 'expired' });
    expect((await events(u.id)).at(-1)).toMatchObject({ from_state: 'active', to_state: 'expired', actor: 'reconcile' });
  });

  it('cannot be revoked once ended', async () => {
    const u = await fresh();
    await cli('grant', '--user', u.id, '--until', '2026-12-10', '--reason', 'short trial');
    const later = new Date(NOW.getTime() + 10 * DAY);
    const code = await runCompCli(['revoke', '--user', u.id], {
      config: h.db.config,
      now: () => later,
      out: () => undefined,
      err: () => undefined,
    });
    expect(code).toBe(1);
  });
});

describe('comp:revoke', () => {
  it('ends every running grant at once, with a support event', async () => {
    const u = await fresh();
    await cli('grant', '--user', u.id, '--until', '2027-01-31', '--reason', 'a');
    await cli('grant', '--user', u.id, '--reason', 'b');
    const r = await cli('revoke', '--phone', u.phone);

    expect(r.code).toBe(0);
    expect(r.json).toEqual({ userId: u.id, premium: false, source: 'comp', expiresAt: NOW.toISOString(), state: 'revoked' });
    const grants = await sql('select revoked_at from comp_grants where user_id = ?', [u.id]);
    expect(grants.map((g) => new Date(g.revoked_at).getTime())).toEqual([NOW.getTime(), NOW.getTime()]);
    expect((await events(u.id)).at(-1)).toEqual({
      from_state: 'active',
      to_state: 'revoked',
      reason: 'comp_revoke',
      actor: 'support',
      purchase_id: null,
    });
    expect(await billingEntitlements.isPremium(em(), u.id, NOW)).toBe(false);
  });

  it('refuses when nothing runs, and changes nothing', async () => {
    const u = await fresh();
    const r = await cli('revoke', '--user', u.id);
    expect(r).toMatchObject({ code: 1, err: 'error: the user has no running comp grant' });
    expect(await events(u.id)).toEqual([]);
  });

  it('a grant after a revoke starts access again', async () => {
    const u = await fresh();
    await cli('grant', '--user', u.id, '--reason', 'a');
    await cli('revoke', '--user', u.id);
    const r = await cli('grant', '--user', u.id, '--reason', 'again');
    expect(r.json).toMatchObject({ premium: true, state: 'active' });
    expect((await events(u.id)).at(-1)).toMatchObject({ from_state: 'revoked', to_state: 'active' });
  });
});

describe('comp merged with a store purchase', () => {
  it('the longest access wins, and revoking comp leaves the purchase', async () => {
    const u = await fresh();
    await buy(u.id);
    const storeEnd = '2027-01-05T11:00:00.000Z';

    const shorter = await cli('grant', '--user', u.id, '--until', '2026-12-20', '--reason', 'short');
    expect(shorter.json).toMatchObject({ premium: true, source: 'store', expiresAt: storeEnd });

    const longer = await cli('grant', '--user', u.id, '--reason', 'open');
    expect(longer.json).toMatchObject({ premium: true, source: 'comp', expiresAt: COMP_OPEN_ENDED_UNTIL.toISOString() });

    const revoked = await cli('revoke', '--user', u.id);
    expect(revoked.json).toMatchObject({ premium: true, source: 'store', expiresAt: storeEnd, state: 'active' });
    const rows = await sql('select source, state from entitlements where user_id = ? order by source', [u.id]);
    expect(rows).toEqual([
      { source: 'comp', state: 'revoked' },
      { source: 'store', state: 'active' },
    ]);
  });
});

describe('comp CLI refusals', () => {
  it('refuses an unknown or deleted account', async () => {
    expect(await cli('grant', '--phone', '+919999999999', '--reason', 'x')).toMatchObject({
      code: 1,
      err: 'error: no live account matches',
    });
    expect(await cli('grant', '--user', '00000000-0000-4000-8000-000000000000', '--reason', 'x')).toMatchObject({ code: 1 });

    const u = await fresh();
    await sql('update users set deleted_at = now() where id = ?', [u.id]);
    expect(await cli('grant', '--user', u.id, '--reason', 'x')).toMatchObject({ code: 1, err: 'error: no live account matches' });
    expect(await sql('select 1 from comp_grants where user_id = ?', [u.id])).toEqual([]);
  });

  it.each([
    [['grant', '--reason', 'x'], 'give exactly one of --phone or --user'],
    [['grant', '--phone', '+919800000000', '--user', '00000000-0000-4000-8000-000000000000', '--reason', 'x'], 'give exactly one of --phone or --user'],
    [['grant', '--phone', '9876543210', '--reason', 'x'], '--phone must be E.164, for example +919876543210'],
    [['grant', '--user', 'abc', '--reason', 'x'], '--user must be a user id (uuid)'],
  ])('refuses %j', async (argv, message) => {
    expect(await cli(...argv)).toMatchObject({ code: 1, err: `error: ${message}`, json: null });
  });

  it.each([
    ['2027-1-31', '--until must be YYYY-MM-DD'],
    ['2027-02-30', '--until is not a real date'],
    ['2026-12-05', '--until must be in the future'],
  ])('refuses --until %s', async (until, message) => {
    const u = await fresh();
    expect(await cli('grant', '--user', u.id, '--until', until, '--reason', 'x')).toMatchObject({ code: 1, err: `error: ${message}` });
    expect(await sql('select 1 from comp_grants where user_id = ?', [u.id])).toEqual([]);
  });

  it.each([
    [[], 'first argument must be grant or revoke'],
    [['give', '--user', 'x'], 'first argument must be grant or revoke'],
    [['grant', 'revoke', '--reason', 'x'], 'first argument must be grant or revoke'],
    [['grant', '--user', 'x'], '--reason is required'],
    [['grant', '--user', 'x', '--reason', '   '], '--reason is required'],
    [['grant', '--user', 'x', '--reason', 'r'.repeat(501)], '--reason must be at most 500 characters'],
    [['revoke', '--user', 'x', '--reason', 'r'], '--until, --reason and --by only apply to grant'],
    [['revoke', '--user', 'x', '--until', '2027-01-01'], '--until, --reason and --by only apply to grant'],
    [['revoke', '--user', 'x', '--by', 'me'], '--until, --reason and --by only apply to grant'],
  ])('prints usage for %j', async (argv, message) => {
    const r = await cli(...argv);
    expect(r.code).toBe(2);
    expect(r.err).toContain(`error: ${message}\nusage:`);
  });

  it('prints usage for an unknown flag', async () => {
    const r = await cli('grant', '--user', 'x', '--reason', 'r', '--forever');
    expect(r.code).toBe(2);
    expect(r.err).toContain("Unknown option '--forever'");
  });

  it('does not swallow a database error', async () => {
    const u = await fresh();
    await expect(cli('grant', '--user', u.id, '--reason', 'x', '--by', 'b'.repeat(300))).rejects.toThrow();
  });
});

describe('account deletion', () => {
  it('removes the comp grants', async () => {
    const u = await fresh();
    await cli('grant', '--user', u.id, '--reason', 'x');
    await em().transactional((tem) => cleanupDeletedAccount(tem, u.id));
    expect(await sql('select 1 from comp_grants where user_id = ?', [u.id])).toEqual([]);
    expect(await sql('select 1 from entitlements where user_id = ?', [u.id])).toEqual([]);
  });
});

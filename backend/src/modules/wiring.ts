import type { EntityManager } from '@mikro-orm/postgresql';
import type { OnNewUser } from './auth/auth.service.js';
import { billingEntitlements } from './billing/entitlements.js';
import { redeemReferral } from './referrals/referrals.service.js';
import type { EntitlementPort } from './ports.js';

/**
 * Real cross-module wiring for `v1Router` and bootstrap: the only place where
 * auth, billing, referrals, splits and the registry meet.
 */

/**
 * Referral redemption for a brand-new account. Runs inside the sign-up
 * transaction. An invalid, own or already-used code never fails sign-up; only
 * the outcome (a code word, no user id, no referral code) is logged.
 */
export function referralOnNewUser(entitlements: EntitlementPort = billingEntitlements): OnNewUser {
  return async (em, userId, referralCode) => {
    if (referralCode === undefined) return;
    const result = await redeemReferral(em, userId, referralCode, entitlements);
    console.info('referral_redeem', { result });
  };
}

/**
 * Account deletion cleanup, inside the delete transaction (the user row is
 * soft-deleted and anonymised by auth first, so FK cascades do not run).
 *
 * Removed: registry votes (k drops at once), group memberships, groups where
 * the user was the only member (their splits go with them), split counters and tickets,
 * referral rows where the user was the referrer, the user's referral code,
 * referral entitlements, the personal data on store purchases (account link
 * and raw store payload), and the free-text note on splits the user created.
 *
 * Kept, so other members' history and balances stay correct: splits, shares
 * and settlements (they hold only the anonymised user id; the user row has no
 * name, phone or email), the referral row where the user was the referee,
 * store purchase and store entitlement rows (needed for refunds and webhooks),
 * and the append-only `entitlement_events` audit trail (ids and states only).
 */
export async function cleanupDeletedAccount(em: EntityManager, userId: string): Promise<void> {
  const run = (sql: string) => em.execute(sql, [userId] as never[]);
  await run('delete from registry_votes where user_id = ?');
  await run('delete from split_tickets where user_id = ?');
  await run('delete from split_counters where user_id = ?');
  await run('update splits set note = null, updated_at = now() where created_by_id = ? and note is not null');
  // Groups where the leaver is the only member go first (cascade removes their splits and memberships).
  await em.execute(
    `delete from groups g
      where exists (select 1 from group_members m where m.group_id = g.id and m.user_id = ?)
        and not exists (select 1 from group_members m where m.group_id = g.id and m.user_id <> ?)`,
    [userId, userId] as never[],
  );
  await run('delete from group_members where user_id = ?');
  await run('delete from referral_redemptions where referrer_id = ?');
  await run('update users set referral_code = null, updated_at = now() where id = ?');
  await run("delete from entitlements where user_id = ? and source = 'referral'");
  await run('update store_purchases set account_link = null, raw_last_verified = null, updated_at = now() where user_id = ?');
}

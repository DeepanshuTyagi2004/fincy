import type { EntityManager } from '@mikro-orm/postgresql';
import type { OnNewUser } from './auth/auth.service.js';
import { billingEntitlements } from './billing/entitlements.js';
import type { Config } from '../config.js';
import { detachOwnedFiles } from './files/file-attach.js';
import { redeemReferral, refereeHashes } from './referrals/referrals.service.js';
import type { EntitlementPort } from './ports.js';

/**
 * Real cross-module wiring for `v1Router` and bootstrap: the only place where
 * auth, billing, referrals, splits and the registry meet.
 */

/**
 * Referral redemption for a brand-new account. Runs inside the sign-up
 * transaction. An invalid, own or already-used code, or a thrown error, never fails sign-up; only
 * the outcome (a code word, no user id, no referral code) is logged.
 */
export function referralOnNewUser(
  config: Pick<Config, 'REGISTRY_PEPPER'>,
  entitlements: EntitlementPort = billingEntitlements,
): OnNewUser {
  return async (em, userId, referralCode, identity) => {
    if (referralCode === undefined) return;
    try {
      const [hash, ...alsoSeen] = refereeHashes(config.REGISTRY_PEPPER, identity);
      const result = await redeemReferral(em, userId, referralCode, entitlements, hash, alsoSeen);
      console.info('referral_redeem', { result });
    } catch {
      // The redemption row and both grants share one savepoint, so nothing partial survives.
      console.info('referral_redeem', { result: 'error' });
    }
  };
}

/**
 * Account deletion cleanup, inside the delete transaction (the user row is
 * soft-deleted and anonymised by auth first, so FK cascades do not run).
 *
 * Removed: registry votes (k drops at once), group memberships, groups where
 * the user was the only current member (their splits go with them), invite codes the user created, member
 * invites sent to or by the user, one-to-one connections, split counters and tickets,
 * referral rows where the user was the referrer, the user's referral code,
 * every entitlement row, devices (ids and attestation keys), refresh tokens, push
 * tokens and security events, the personal data on store purchases (account link and raw
 * store payload), and the free-text note on splits and settle-ups the user created.
 * Photos the user uploaded are detached from their split or group here. They are removed from the store and
 * the table after this transaction commits (`removeOwnedFiles`, wired in `v1Router`); the hourly purge job
 * takes unattached files of deleted accounts, so it finishes a removal that failed or never ran.
 * Later store syncs (reconcile, webhooks) only update a deleted user's purchase
 * state and expiry: never the raw payload, account link or entitlements.
 *
 * Kept, so other members' history and balances stay correct: splits, shares
 * and settlements (they hold only the anonymised user id; the user row has no
 * name, phone or email), the referral row where the user was the referee,
 * store purchase rows (state and expiry only, for refund and webhook mapping),
 * and the append-only `entitlement_events` audit trail (ids and states only).
 */
export async function cleanupDeletedAccount(em: EntityManager, userId: string): Promise<void> {
  const run = (sql: string) => em.execute(sql, [userId] as never[]);
  await run('delete from registry_votes where user_id = ?');
  await run('delete from bank_requests where user_id = ?');
  await run('delete from split_tickets where user_id = ?');
  await run('delete from split_counters where user_id = ?');
  await run('update splits set note = null, updated_at = now() where created_by_id = ? and note is not null');
  await run('update settlements set note = null, updated_at = now() where user_id = ? and note is not null');
  await detachOwnedFiles(em, userId);
  // Groups where the leaver is the only CURRENT member go first (members who left do not count; cascade removes
  // their splits, memberships and pending invites), so no old invite code can reach a group nobody is in.
  await em.execute(
    `delete from groups g
      where exists (select 1 from group_members m where m.group_id = g.id and m.user_id = ? and m.left_at is null)
        and not exists (select 1 from group_members m where m.group_id = g.id and m.user_id <> ? and m.left_at is null)`,
    [userId, userId] as never[],
  );
  await run('delete from group_invites where created_by_id = ?');
  await em.execute('delete from group_member_invites where inviter_id = ? or invitee_id = ?', [userId, userId] as never[]);
  await em.execute('delete from connections where user_a_id = ? or user_b_id = ?', [userId, userId] as never[]);
  await run('delete from group_members where user_id = ?');
  await run('delete from referral_redemptions where referrer_id = ?');
  await run('update users set referral_code = null, updated_at = now() where id = ?');
  await run('delete from entitlements where user_id = ?');
  await run('delete from comp_grants where user_id = ?');
  // Sessions and devices are revoked by auth; here they are erased, since a device id and attestation key are re-linkable.
  await run('delete from refresh_tokens where user_id = ?');
  await run('delete from security_events where user_id = ?');
  await run('delete from devices where user_id = ?');
  await run('delete from push_tokens where user_id = ?');
  await run('update store_purchases set account_link = null, raw_last_verified = null, updated_at = now() where user_id = ?');
}

import { createHmac } from "node:crypto";
import type { EntityManager } from "@mikro-orm/postgresql";
import { HttpError } from "../../http/errors.js";
import type { EntitlementPort } from "../ports.js";
import { UserSchema } from "../users/user.entity.js";
import { ReferralRedemptionSchema } from "./referral.entity.js";

/** No 0/O/1/I: codes get read aloud and typed by hand. */
const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ";
const DIGITS = "23456789";
export const REFERRAL_DAYS = 30;
const MAX_ATTEMPTS = 50;
const UNIQUE_VIOLATION = "23505";

const pick = (alphabet: string, rng: () => number) =>
  alphabet[Math.floor(rng() * alphabet.length)]!;

/**
 * Six characters: up to five letters from the name, padded with random
 * letters, then a digit (AARAV7 style). `attempt` shortens the name part so
 * repeated collisions spread out.
 */
export function generateCode(
  name: string,
  attempt: number,
  rng: () => number = Math.random,
): string {
  const fromName = [...name.toUpperCase()].filter((c) => LETTERS.includes(c));
  const keep = Math.max(0, 5 - Math.floor(attempt / 2));
  let code = fromName.slice(0, keep).join("");
  while (code.length < 5) code += pick(LETTERS, rng);
  return code + pick(DIGITS, rng);
}

/** Returns the user's code, creating a unique one on first use. */
export async function ensureReferralCode(
  em: EntityManager,
  userId: string,
  rng: () => number = Math.random,
): Promise<string> {
  const user = await em.findOneOrFail(UserSchema, { id: userId });
  if (user.referralCode) return user.referralCode;
  for (let attempt = 0; attempt < MAX_ATTEMPTS; attempt++) {
    const code = generateCode(user.name, attempt, rng);
    // Atomic claim: only an unset code is written, and only if nobody has it.
    let claimed: { referral_code: string }[];
    try {
      claimed = (await em.execute(
        `update users set referral_code = ?, updated_at = now()
        where id = ? and referral_code is null
          and not exists (select 1 from users where referral_code = ?) returning referral_code`,
        [code, userId, code] as never[],
      )) as unknown as { referral_code: string }[];
    } catch (err) {
      // Lost a race for this code between the check and the write: try the next candidate.
      if ((err as { code?: string }).code !== UNIQUE_VIOLATION) throw err;
      continue;
    }
    if (claimed.length === 1) return claimed[0]!.referral_code;
    const fresh = await em.fork().findOneOrFail(UserSchema, { id: userId });
    if (fresh.referralCode) return fresh.referralCode;
  }
  throw new HttpError(500, "internal_error");
}

export async function referralStats(
  em: EntityManager,
  userId: string,
  rng?: () => number,
) {
  const code = await ensureReferralCode(em, userId, rng);
  const joined = await em.count(ReferralRedemptionSchema, { referrer: userId });
  return { code, joined, freeMonthsEarned: joined };
}

export type RedeemResult =
  "redeemed" | "invalid_code" | "self" | "already_redeemed";

/**
 * Keyed hash of the identity that signs up: the verified phone number, else the Firebase
 * uid (Google/Apple), else the Truecaller id. The same person re-creating an account gets
 * the same value, so a referral can be redeemed once per person, not once per account.
 */
export function refereeHash(
  pepper: string,
  identity: { phone?: string | undefined; firebaseUid?: string | undefined; truecallerId?: string | undefined },
): string {
  const subject =
    identity.phone !== undefined ? `phone:${identity.phone}` : `uid:${identity.firebaseUid ?? identity.truecallerId}`;
  return createHmac("sha256", pepper).update(`referee:${subject}`).digest("hex");
}

/**
 * Once per person (the hash outlives account deletion), never your own code. Both users get a 30-day referral
 * entitlement. Safe to call twice: the second call changes nothing. The
 * redemption row and both grants commit together.
 */
export async function redeemReferral(
  em: EntityManager,
  newUserId: string,
  code: string,
  entitlements: EntitlementPort,
  hash: string,
): Promise<RedeemResult> {
  const referrer = await em.findOne(UserSchema, {
    referralCode: code.trim().toUpperCase(),
    deletedAt: null,
  });
  if (referrer === null) return "invalid_code";
  if (referrer.id === newUserId) return "self";
  return em.transactional(async (tem) => {
    const inserted = (await tem.execute(
      `insert into referral_redemptions (id, created_at, updated_at, new_user_id, referrer_id, referee_hash)
       values (?, now(), now(), ?, ?, ?) on conflict do nothing returning id`,
      [crypto.randomUUID(), newUserId, referrer.id, hash] as never[],
    )) as unknown as unknown[];
    if (inserted.length === 0) return "already_redeemed" as const;
    await entitlements.grantReferral(tem, newUserId, REFERRAL_DAYS);
    await entitlements.grantReferral(tem, referrer.id, REFERRAL_DAYS);
    return "redeemed" as const;
  });
}

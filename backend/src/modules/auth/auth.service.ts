import { createHash, randomBytes } from 'node:crypto';
import { LockMode, UniqueConstraintViolationException } from '@mikro-orm/core';
import type { EntityManager } from '@mikro-orm/postgresql';
import type { Config } from '../../config.js';
import { signAccessToken, ACCESS_TOKEN_TTL_SEC } from '../../http/access-token.js';
import { HttpError } from '../../http/errors.js';
import { PushTokenSchema } from '../push/push.entity.js';
import { DeviceSchema, UserSchema } from '../users/user.entity.js';
import { toUserDto, type User } from '../users/user.dto.js';
import { RefreshTokenSchema, SecurityEventSchema } from './auth.entity.js';

export const REFRESH_TTL_MS = 30 * 24 * 3600 * 1000;
/** How long after a rotation the same device may present the rotated token again: the reply may be lost (#210). */
export const REFRESH_RETRY_MS = 10 * 60 * 1000;

export type OnNewUser = (em: EntityManager, userId: string, referralCode: string | undefined, identity: VerifiedIdentity) => Promise<void>;

/** A provider-verified identity. Firebase sets `firebaseUid`; Truecaller sets `truecallerId`. */
export interface VerifiedIdentity {
  phone?: string;
  email?: string;
  firebaseUid?: string;
  truecallerId?: string;
  /** See `FirebaseIdentity.providerIds`. */
  providerIds?: string[];
}

export interface DeviceInfo {
  deviceId: string;
  platform: 'android' | 'ios';
}

export interface Session {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

export interface SignInResult extends Session {
  user: User;
  isNew: boolean;
}

export const hashToken = (token: string) => createHash('sha256').update(token).digest('hex');

/** 256 random bits, opaque. */
const newToken = () => randomBytes(32).toString('base64url');

async function issueRefreshToken(
  em: EntityManager,
  userId: string,
  deviceId: string,
  familyId: string,
  parentId: string | null,
): Promise<{ token: string; id: string }> {
  const token = newToken();
  const row = em.create(RefreshTokenSchema, {
    user: userId,
    deviceId,
    familyId,
    parentId,
    tokenHash: hashToken(token),
    expiresAt: new Date(Date.now() + REFRESH_TTL_MS),
  } as never);
  await em.flush();
  return { token, id: (row as { id: string }).id };
}

async function findOrCreateUser(
  em: EntityManager,
  identity: VerifiedIdentity,
): Promise<{ user: { id: string } & Record<string, any>; isNew: boolean }> {
  // Deterministic: uid match first, then phone. Two different users is a conflict (no auto-merge).
  const byUid = identity.firebaseUid
    ? ((await em.findOne(UserSchema, { firebaseUid: identity.firebaseUid, deletedAt: null } as never)) as any)
    : null;
  const byPhone = identity.phone
    ? ((await em.findOne(UserSchema, { phoneE164: identity.phone, deletedAt: null } as never)) as any)
    : null;
  if (byUid !== null && byPhone !== null && byUid.id !== byPhone.id) throw new HttpError(409, 'identity_conflict');
  const existing = byUid ?? byPhone;
  // Deleted while we waited for it: look again, and the number signs up anew.
  if (existing !== null && !(await lockLiveUser(em, existing.id))) return findOrCreateUser(em, identity);
  if (existing !== null) {
    // Read before the lock: another sign-in may have linked an identity since.
    await em.refresh(existing);
    // The number belongs to an account already linked to another Firebase identity.
    if (identity.firebaseUid && existing.firebaseUid && existing.firebaseUid !== identity.firebaseUid) {
      throw new HttpError(409, 'identity_conflict');
    }
    if (identity.firebaseUid && !existing.firebaseUid) existing.firebaseUid = identity.firebaseUid;
    if (identity.truecallerId) existing.truecallerId = identity.truecallerId;
    if (identity.email && !existing.email) existing.email = identity.email;
    if (identity.phone && !existing.phoneE164) existing.phoneE164 = identity.phone;
    return { user: existing, isNew: false };
  }
  const user = em.create(UserSchema, {
    phoneE164: identity.phone ?? null,
    firebaseUid: identity.firebaseUid ?? null,
    truecallerId: identity.truecallerId ?? null,
    email: identity.email ?? null,
  } as never) as any;
  return { user, isNew: true };
}

/** Finds or creates the user and device, then opens a new refresh family. Retries once on a sign-up race. */
export async function signIn(
  em: EntityManager,
  config: Config,
  identity: VerifiedIdentity,
  device: DeviceInfo,
  referralCode: string | undefined,
  onNewUser: OnNewUser | undefined,
): Promise<SignInResult> {
  const attempt = () =>
    em.fork().transactional(async (tem) => {
      const { user, isNew } = await findOrCreateUser(tem, identity);
      await tem.flush();
      const userId = user.id as string;
      const known = (await tem.findOne(DeviceSchema, { user: userId, deviceId: device.deviceId } as never)) as any;
      if (known === null) {
        // SIM-change care: an existing number from a device we have not seen. Sign-in still works
        // (the provider re-verified the number); the user's other devices get told.
        if (!isNew) {
          const others = await tem.count(DeviceSchema, { user: userId, revokedAt: null } as never);
          if (others > 0) {
            tem.create(SecurityEventSchema, { user: userId, kind: 'new_device_sign_in', deviceId: device.deviceId } as never);
          }
        }
        tem.create(DeviceSchema, { user: userId, deviceId: device.deviceId, platform: device.platform } as never);
      } else {
        known.platform = device.platform;
        known.lastSeen = new Date();
        known.revokedAt = null;
      }
      if (isNew && onNewUser !== undefined) await onNewUser(tem, userId, referralCode, identity);
      const refresh = await issueRefreshToken(tem, userId, device.deviceId, crypto.randomUUID(), null);
      return {
        accessToken: await signAccessToken(config, userId),
        refreshToken: refresh.token,
        expiresIn: ACCESS_TOKEN_TTL_SEC,
        user: toUserDto(user as never),
        isNew,
      };
    });
  try {
    return await attempt();
  } catch (err) {
    if (!(err instanceof UniqueConstraintViolationException)) throw err;
    return attempt();
  }
}

/**
 * One writer per refresh family at a time, taken before any row lock and held to the end of the transaction.
 * A revoke takes it too: its UPDATE would not see the replacement a running refresh has yet to commit.
 */
const lockFamily = (em: EntityManager, familyId: string) =>
  em.execute('select pg_advisory_xact_lock(hashtextextended(?, 0))', [`refresh:${familyId}`]);

/**
 * The family locks of every live session of a user. Sorted, so two callers take them in the same order, and
 * taken before the user or a token row, the order `refresh` uses.
 */
async function lockUserFamilies(em: EntityManager, userId: string): Promise<void> {
  const families = await em.execute<{ family_id: string }[]>(
    'select distinct family_id from refresh_tokens where user_id = ? and revoked_at is null order by family_id',
    [userId],
  );
  for (const { family_id } of families) await lockFamily(em, family_id);
}

/**
 * Holds a live account's row, so it is neither deleted nor signed out of every device before this transaction
 * ends. False when it is already deleted. `no key update` leaves rows that reference the user free to be written.
 */
async function lockLiveUser(em: EntityManager, userId: string): Promise<boolean> {
  const rows = await em.execute<unknown[]>('select 1 from users where id = ? and deleted_at is null for no key update', [userId]);
  return rows.length > 0;
}

type RefreshOutcome = { ok: true; session: Session } | { ok: false; code: 'invalid_refresh' | 'refresh_reused' };

/**
 * Rotates a refresh token under a row lock. Reuse (or a device mismatch) revokes the whole family.
 * The revoke commits, then the 401 is thrown, so it is not rolled back.
 *
 * One reuse is allowed: the app never got the reply to a refresh. For `REFRESH_RETRY_MS` after the
 * rotation the same device may present the rotated token again, if its replacement was never used.
 * That replacement is retired (used and revoked, so presenting it is reuse) and a new one issued.
 */
export async function refresh(
  em: EntityManager,
  config: Config,
  presented: string,
  deviceId: string,
): Promise<Session> {
  const outcome = await em.fork().transactional<RefreshOutcome>(async (tem) => {
    const tokenHash = hashToken(presented);
    // The family lock comes first: a retry holds the rotated row and needs its replacement, whose own
    // refresh would otherwise hold that one and wait on the same user (deadlock).
    const known = (await tem.findOne(RefreshTokenSchema, { tokenHash } as never)) as any;
    if (known !== null) await lockFamily(tem, known.familyId);
    const row = (await tem.findOne(
      RefreshTokenSchema,
      { tokenHash } as never,
      { lockMode: LockMode.PESSIMISTIC_WRITE, populate: ['user'] as never, refresh: true },
    )) as any;
    if (row === null) return { ok: false, code: 'invalid_refresh' };
    const now = new Date();
    const revokeFamily = () =>
      tem.nativeUpdate(RefreshTokenSchema, { familyId: row.familyId, revokedAt: null } as never, { revokedAt: now } as never);
    if (row.usedAt !== null) {
      const retry =
        row.revokedAt === null && row.expiresAt > now && row.deviceId === deviceId && now.getTime() - row.usedAt.getTime() <= REFRESH_RETRY_MS;
      const unused = retry
        ? ((await tem.findOne(RefreshTokenSchema, { familyId: row.familyId, parentId: row.id, usedAt: null, revokedAt: null } as never)) as any)
        : null;
      if (unused === null) {
        await revokeFamily();
        return { ok: false, code: 'refresh_reused' };
      }
      unused.usedAt = now;
      unused.revokedAt = now;
    } else {
      if (row.revokedAt !== null || row.expiresAt <= now) return { ok: false, code: 'invalid_refresh' };
      if (row.deviceId !== deviceId) {
        await revokeFamily();
        return { ok: false, code: 'invalid_refresh' };
      }
    }
    const device = await tem.findOne(DeviceSchema, { user: row.user.id, deviceId } as never);
    if (row.user.deletedAt !== null || device === null || (device as any).revokedAt !== null) {
      await revokeFamily();
      return { ok: false, code: 'invalid_refresh' };
    }
    // A retry keeps the first rotation time, so it cannot stretch its own window.
    row.usedAt ??= now;
    (device as any).lastSeen = now;
    const next = await issueRefreshToken(tem, row.user.id, deviceId, row.familyId, row.id);
    return {
      ok: true,
      session: {
        accessToken: await signAccessToken(config, row.user.id),
        refreshToken: next.token,
        expiresIn: ACCESS_TOKEN_TTL_SEC,
      },
    };
  });
  if (!outcome.ok) throw new HttpError(401, outcome.code);
  return outcome.session;
}

/** Revokes the family of one of the caller's own tokens. Unknown tokens are ignored (idempotent). */
export async function logout(em: EntityManager, userId: string, presented: string): Promise<void> {
  await em.transactional(async (tem) => {
    const row = (await tem.findOne(RefreshTokenSchema, { tokenHash: hashToken(presented), user: userId } as never)) as any;
    if (row === null) return;
    await lockFamily(tem, row.familyId);
    await tem.nativeUpdate(RefreshTokenSchema, { familyId: row.familyId, revokedAt: null } as never, { revokedAt: new Date() } as never);
  });
}

/** Soft delete: clears identifiers (so the number can sign up again), revokes every session and device. */
export async function deleteAccount(
  em: EntityManager,
  userId: string,
  onAccountDeleted: (em: EntityManager, userId: string) => Promise<void>,
): Promise<void> {
  await em.transactional(async (tem) => {
    const now = new Date();
    await lockUserFamilies(tem, userId);
    await tem.nativeUpdate(
      UserSchema,
      { id: userId, deletedAt: null } as never,
      { deletedAt: now, phoneE164: null, firebaseUid: null, truecallerId: null, email: null, name: '' } as never,
    );
    await tem.nativeUpdate(RefreshTokenSchema, { user: userId, revokedAt: null } as never, { revokedAt: now } as never);
    await tem.nativeUpdate(DeviceSchema, { user: userId, revokedAt: null } as never, { revokedAt: now } as never);
    await onAccountDeleted(tem, userId);
  });
}

/** Sign out of every device: revokes all refresh families and device sessions, and forgets every push token so no signed-out phone is notified. */
export async function logoutAll(em: EntityManager, userId: string): Promise<void> {
  await em.transactional(async (tem) => {
    const now = new Date();
    await lockUserFamilies(tem, userId);
    // Waits out a sign-in that is committing, so its session is revoked below.
    await lockLiveUser(tem, userId);
    await tem.nativeUpdate(RefreshTokenSchema, { user: userId, revokedAt: null } as never, { revokedAt: now } as never);
    await tem.nativeUpdate(DeviceSchema, { user: userId, revokedAt: null } as never, { revokedAt: now } as never);
    await tem.nativeDelete(PushTokenSchema, { user: userId } as never);
  });
}

export interface SecurityNotice {
  id: string;
  kind: 'new_device_sign_in';
  deviceId: string;
  createdAt: Date;
}

/** Undelivered new-device notices for a user, oldest first. For the notifications task. */
export async function pendingSecurityNotices(em: EntityManager, userId: string): Promise<SecurityNotice[]> {
  const rows = (await em.find(
    SecurityEventSchema,
    { user: userId, deliveredAt: null } as never,
    { orderBy: { createdAt: 'asc' } as never },
  )) as any[];
  return rows.map((r) => ({ id: r.id, kind: r.kind, deviceId: r.deviceId, createdAt: r.createdAt }));
}

/** Marks notices delivered, scoped to the user. */
export async function markSecurityNoticesDelivered(em: EntityManager, userId: string, ids: string[]): Promise<void> {
  await em.nativeUpdate(SecurityEventSchema, { user: userId, id: { $in: ids } } as never, { deliveredAt: new Date() } as never);
}

import { randomInt } from 'node:crypto';
import type { EntityManager } from '@mikro-orm/postgresql';
import { HttpError } from '../../http/errors.js';
import { GroupInviteSchema, GroupMemberSchema } from './splits.entity.js';
import { getGroup, requireMember } from './splits.service.js';

/** No 0, O, 1 or I: a code read aloud or typed by hand stays unambiguous. */
export const INVITE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
export const INVITE_CODE_LENGTH = 8;
export const INVITE_TTL_MS = 7 * 24 * 60 * 60 * 1000;
export const MAX_INVITE_JOINS = 20;
export const MAX_GROUP_MEMBERS = 50;
const UNIQUE_VIOLATION = '23505';

export function generateInviteCode(randomIndex: (max: number) => number = randomInt): string {
  let code = '';
  for (let i = 0; i < INVITE_CODE_LENGTH; i++) code += INVITE_ALPHABET[randomIndex(INVITE_ALPHABET.length)];
  return code;
}

export async function createInvite(
  em: EntityManager,
  userId: string,
  groupId: string,
  now: Date,
  newCode: () => string = generateInviteCode,
): Promise<{ code: string; expiresAt: string }> {
  await requireMember(em, groupId, userId);
  const expiresAt = new Date(now.getTime() + INVITE_TTL_MS);
  for (;;) {
    const code = newCode();
    try {
      // Own transaction: the unique code check happens at commit.
      await em.transactional(async (tx) => {
        tx.create(GroupInviteSchema, { group: groupId, createdBy: userId, code, expiresAt } as never);
      });
      return { code, expiresAt: expiresAt.toISOString() };
    } catch (err) {
      if ((err as { code?: string }).code !== UNIQUE_VIOLATION) throw err;
    }
  }
}

export async function revokeInvite(em: EntityManager, userId: string, groupId: string, code: string, now: Date): Promise<void> {
  await requireMember(em, groupId, userId);
  const invite = await em.findOne(GroupInviteSchema, { group: groupId, code });
  if (invite === null) throw new HttpError(404, 'not_found');
  invite.revokedAt ??= now;
  await em.flush();
}

const invalid = () => new HttpError(404, 'invite_invalid');

/**
 * Joins the code's group. Unknown, expired, revoked and used-up codes all give
 * the same 404 (no oracle). A repeat join by a member is a no-op that returns
 * the group. The group row is locked so the 50-member cap cannot be raced past.
 */
export async function joinByCode(em: EntityManager, userId: string, rawCode: string, now: Date) {
  const code = rawCode.trim().toUpperCase();
  const groupId = await em.transactional(async (tx) => {
    const invite = await tx.findOne(GroupInviteSchema, { code });
    if (invite === null || invite.revokedAt !== null || invite.expiresAt.getTime() <= now.getTime()) throw invalid();
    const gid = invite.group.id;
    await tx.execute('select id from groups where id = ? for update', [gid] as never[]);
    if ((await tx.count(GroupMemberSchema, { group: gid, user: userId })) > 0) return gid;
    // Re-read under the lock: another join may have used the last slot.
    await tx.refresh(invite);
    if (invite.revokedAt !== null || invite.joinCount >= MAX_INVITE_JOINS) throw invalid();
    if ((await tx.count(GroupMemberSchema, { group: gid })) >= MAX_GROUP_MEMBERS) throw new HttpError(409, 'group_full');
    tx.create(GroupMemberSchema, { group: gid, user: userId } as never);
    invite.joinCount += 1;
    return gid;
  });
  return getGroup(em, userId, groupId);
}

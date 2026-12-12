import type { EntityManager } from '@mikro-orm/postgresql';
import { HttpError } from '../../http/errors.js';
import type { EntitlementPort } from '../ports.js';
import { UserSchema } from '../users/user.entity.js';
import {
  GroupMemberSchema,
  GroupSchema,
  SettlementSchema,
  SplitSchema,
  SplitShareSchema,
  SplitTicketSchema,
} from './splits.entity.js';

/** A free account may save 3 splits a day; 4 and 5 need a countdown ticket (#65). */
export const FREE_DAILY_SPLITS = 3;
export const FREE_DAILY_SPLITS_WITH_TICKET = 5;
export const TICKET_MIN_AGE_MS = 10_000;
const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;

/** IST calendar day (YYYY-MM-DD) of an instant. IST has no DST. */
export function istDay(at: Date): string {
  return new Date(at.getTime() + IST_OFFSET_MS).toISOString().slice(0, 10);
}

type Row = Record<string, unknown>;
const rows = async (em: EntityManager, sql: string, params: unknown[]): Promise<Row[]> =>
  (await em.execute(sql, params as never[])) as unknown as Row[];

export interface Balance {
  userId: string;
  name: string;
  orbHue: string;
  netPaise: number;
}

export interface SplitDto {
  id: string;
  groupId: string | null;
  paise: number;
  note: string | null;
  payerUserId: string;
  createdBy: string;
  shares: { userId: string; paise: number }[];
  createdAt: string;
}

export interface SplitInput {
  groupId?: string | undefined;
  paise: number;
  note?: string | undefined;
  payerUserId: string;
  shares: { userId: string; paise: number }[];
  ticket?: string | undefined;
  waited?: boolean | undefined;
}

async function existingUserIds(em: EntityManager, ids: string[]): Promise<Set<string>> {
  const users = await em.find(UserSchema, { id: { $in: ids }, deletedAt: null });
  return new Set(users.map((u) => u.id));
}

async function memberIds(em: EntityManager, groupId: string): Promise<Set<string>> {
  const members = await em.find(GroupMemberSchema, { group: groupId });
  return new Set(members.map((m) => m.user.id));
}

/**
 * Outside a group, a split or settlement needs the caller and every other person to share at
 * least one group (403 `not_connected`). Ids are only ever learned through groups, so honest use
 * is unaffected; a stranger holding a leaked UUID cannot write into someone's balances.
 */
async function requireConnected(em: EntityManager, userId: string, others: string[]): Promise<void> {
  const wanted = [...new Set(others.filter((id) => id !== userId))];
  if (wanted.length === 0) return;
  const found = await rows(
    em,
    `select distinct other.user_id from group_members me
       join group_members other on other.group_id = me.group_id
      where me.user_id = ? and other.user_id in (${wanted.map(() => '?').join(', ')})`,
    [userId, ...wanted],
  );
  if (found.length !== wanted.length) throw new HttpError(403, 'not_connected');
}

/** Throws 404 unless `userId` is a member of the group (object-level authz). */
export async function requireMember(em: EntityManager, groupId: string, userId: string): Promise<void> {
  if ((await em.count(GroupMemberSchema, { group: groupId, user: userId })) === 0) {
    throw new HttpError(404, 'not_found');
  }
}

export async function createGroup(em: EntityManager, userId: string, name: string, memberUserIds: string[]) {
  const ids = [...new Set([userId, ...memberUserIds])];
  if ((await existingUserIds(em, ids)).size !== ids.length) throw new HttpError(400, 'invalid_members');
  // Others can only be added when they already share a group with the creator; new people join by invite code.
  await requireConnected(em, userId, ids);
  const group = em.create(GroupSchema, { name, createdBy: userId } as never);
  for (const id of ids) em.create(GroupMemberSchema, { group: group.id, user: id } as never);
  await em.flush();
  return { id: group.id, name, createdAt: group.createdAt.toISOString(), memberCount: ids.length };
}

export async function listGroups(em: EntityManager, userId: string) {
  const mine = await em.find(GroupMemberSchema, { user: userId }, { populate: ['group'] });
  const counts = await rows(
    em,
    `select group_id, count(*) as n from group_members
      where group_id in (select group_id from group_members where user_id = ?) group by group_id`,
    [userId],
  );
  const sizes = new Map(counts.map((r) => [r.group_id as string, Number(r.n)]));
  return mine
    .map((m) => m.group)
    .sort((x, y) => y.createdAt.getTime() - x.createdAt.getTime())
    .map((g) => ({ id: g.id, name: g.name, createdAt: g.createdAt.toISOString(), memberCount: sizes.get(g.id)! }));
}

export async function getGroup(em: EntityManager, userId: string, groupId: string) {
  await requireMember(em, groupId, userId);
  const group = await em.findOneOrFail(GroupSchema, { id: groupId });
  const members = await rows(
    em,
    `select u.id, u.name, u.orb_hue from group_members m join users u on u.id = m.user_id
      where m.group_id = ? order by m.created_at, u.id`,
    [groupId],
  );
  const splits = await em.find(SplitSchema, { group: groupId }, { orderBy: { createdAt: 'desc' } });
  return {
    id: group.id,
    name: group.name,
    createdAt: group.createdAt.toISOString(),
    members: members.map((r) => ({ userId: r.id as string, name: r.name as string, orbHue: r.orb_hue as string })),
    expenses: await toSplitDtos(em, splits),
    balances: await balances(em, userId, groupId),
  };
}

async function toSplitDtos(em: EntityManager, splits: { id: string }[]): Promise<SplitDto[]> {
  if (splits.length === 0) return [];
  const full = await em.find(SplitSchema, { id: { $in: splits.map((s) => s.id) } }, { orderBy: { createdAt: 'desc' } });
  const shares = await em.find(SplitShareSchema, { split: { $in: full.map((s) => s.id) } });
  return full.map((s) => ({
    id: s.id,
    groupId: s.group!.id, // only called for group splits
    paise: s.paise,
    note: s.note ?? null,
    payerUserId: s.payer.id,
    createdBy: s.createdBy.id,
    shares: shares.filter((x) => x.split.id === s.id).map((x) => ({ userId: x.user.id, paise: x.paise })),
    createdAt: s.createdAt.toISOString(),
  }));
}

/**
 * Net per counterpart, from `userId`'s view: positive = they owe `userId`.
 * Group balances (`groupId` set) use that group's splits and settlements only.
 */
export async function balances(em: EntityManager, userId: string, groupId?: string): Promise<Balance[]> {
  const scope = groupId === undefined ? '' : ' and s.group_id = ?';
  const scopeParams = groupId === undefined ? [] : [groupId];
  const gs = groupId === undefined ? '' : ' and group_id = ?';
  const settlements = `union all select with_user_id, case direction when 'paid' then paise else -paise end from settlements where user_id = ?${gs}
         union all select user_id, case direction when 'paid' then -paise else paise end from settlements where with_user_id = ?${gs}`;
  const params = [userId, userId, ...scopeParams, userId, userId, ...scopeParams, userId, ...scopeParams, userId, ...scopeParams];
  const result = await rows(
    em,
    `select t.other_id, sum(t.net) as net, u.name, u.orb_hue
       from (
         select ss.user_id as other_id, ss.paise as net from split_shares ss join splits s on s.id = ss.split_id
          where s.payer_id = ? and ss.user_id <> ?${scope}
         union all
         select s.payer_id, -ss.paise from split_shares ss join splits s on s.id = ss.split_id
          where ss.user_id = ? and s.payer_id <> ?${scope}
         ${settlements}
       ) t join users u on u.id = t.other_id
      group by t.other_id, u.name, u.orb_hue
     having sum(t.net) <> 0
      order by u.name, t.other_id`,
    params,
  );
  return result.map((r) => ({
    userId: r.other_id as string,
    name: r.name as string,
    orbHue: r.orb_hue as string,
    netPaise: Number(r.net),
  }));
}

export async function splitsToday(em: EntityManager, userId: string, day: string): Promise<number> {
  const found = await rows(em, 'select count from split_counters where user_id = ? and day = ?', [userId, day]);
  return found.length === 0 ? 0 : Number(found[0]!.count);
}

export async function issueTicket(em: EntityManager, userId: string, now: Date) {
  const day = istDay(now);
  // Opportunistic purge: tickets only matter on their own IST day.
  await em.execute('delete from split_tickets where day < ?', [day] as never[]);
  const ticket = em.create(SplitTicketSchema, { user: userId, day, issuedAt: now } as never);
  await em.flush();
  return { ticket: ticket.id, issuedAt: now.toISOString(), splitsToday: await splitsToday(em, userId, day) };
}

async function validateParticipants(em: EntityManager, userId: string, input: SplitInput): Promise<void> {
  const shareIds = input.shares.map((s) => s.userId);
  if (new Set(shareIds).size !== shareIds.length) throw new HttpError(400, 'duplicate_share');
  if (input.shares.reduce((sum, s) => sum + s.paise, 0) !== input.paise) throw new HttpError(400, 'shares_mismatch');
  const participants = [...new Set([input.payerUserId, ...shareIds])];
  if (input.groupId === undefined) {
    // Outside a group the caller must be in the split; in a group any member may record it (#171).
    if (!participants.includes(userId)) throw new HttpError(400, 'not_a_participant');
    if ((await existingUserIds(em, participants)).size !== participants.length) throw new HttpError(400, 'invalid_members');
    await requireConnected(em, userId, participants);
    return;
  }
  await requireMember(em, input.groupId, userId);
  const members = await memberIds(em, input.groupId);
  if (!participants.every((id) => members.has(id))) throw new HttpError(400, 'invalid_members');
}

/**
 * Saves a split and counts it against the creator's IST-day limit. The
 * counter row is locked `FOR UPDATE` in the same transaction that inserts the
 * split, so parallel requests are serialised and can never exceed the limit.
 */
export async function createSplit(
  em: EntityManager,
  userId: string,
  input: SplitInput,
  entitlements: EntitlementPort,
  now: Date,
): Promise<SplitDto> {
  await validateParticipants(em, userId, input);
  const premium = await entitlements.isPremium(em, userId, now);
  const day = istDay(now);
  return em.transactional(async (tem) => {
    await tem.execute(
      `insert into split_counters (id, created_at, updated_at, user_id, day, count)
       values (?, now(), now(), ?, ?, 0) on conflict (user_id, day) do nothing`,
      [crypto.randomUUID(), userId, day] as never[],
    );
    const locked = await rows(tem, 'select count from split_counters where user_id = ? and day = ? for update', [userId, day]);
    const count = Number(locked[0]!.count);
    if (!premium && count >= FREE_DAILY_SPLITS) {
      if (count >= FREE_DAILY_SPLITS_WITH_TICKET) throw new HttpError(402, 'split_limit', { splitsToday: count });
      await consumeTicket(tem, userId, day, input, now, count);
    }
    const split = tem.create(SplitSchema, {
      group: input.groupId ?? null,
      createdBy: userId,
      payer: input.payerUserId,
      paise: input.paise,
      note: input.note ?? null,
    } as never);
    for (const s of input.shares) tem.create(SplitShareSchema, { split: split.id, user: s.userId, paise: s.paise } as never);
    await tem.flush();
    await tem.execute('update split_counters set count = count + 1, updated_at = now() where user_id = ? and day = ?', [userId, day] as never[]);
    return {
      id: split.id,
      groupId: input.groupId ?? null,
      paise: input.paise,
      note: input.note ?? null,
      payerUserId: input.payerUserId,
      createdBy: userId,
      shares: input.shares.map((s) => ({ userId: s.userId, paise: s.paise })),
      createdAt: split.createdAt.toISOString(),
    };
  });
}

/** One-shot: marks the ticket used only if it is this user's, unused, from today and old enough. */
async function consumeTicket(em: EntityManager, userId: string, day: string, input: SplitInput, now: Date, count: number) {
  const refuse = () => new HttpError(409, 'countdown_required', { splitsToday: count });
  if (input.waited !== true || input.ticket === undefined) throw refuse();
  const used = await rows(
    em,
    `update split_tickets set used_at = ?, updated_at = now()
      where id = ? and user_id = ? and day = ? and used_at is null and issued_at <= ? returning id`,
    [now.toISOString(), input.ticket, userId, day, new Date(now.getTime() - TICKET_MIN_AGE_MS).toISOString()],
  );
  if (used.length === 0) throw refuse();
}

export async function createSettlement(
  em: EntityManager,
  userId: string,
  withUserId: string,
  paise: number,
  direction: 'paid' | 'received',
  groupId?: string,
) {
  if (groupId !== undefined) {
    const members = await memberIds(em, groupId);
    if (!members.has(userId) || !members.has(withUserId)) throw new HttpError(403, 'forbidden');
  }
  if (withUserId === userId || !(await existingUserIds(em, [withUserId])).has(withUserId)) {
    throw new HttpError(400, 'invalid_members');
  }
  if (groupId === undefined) await requireConnected(em, userId, [withUserId]);
  const s = em.create(SettlementSchema, { user: userId, withUser: withUserId, group: groupId ?? null, paise, direction } as never);
  await em.flush();
  return { id: s.id, withUserId, groupId: groupId ?? null, paise, direction, createdAt: s.createdAt.toISOString() };
}

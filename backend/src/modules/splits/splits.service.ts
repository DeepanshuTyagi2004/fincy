import { createHash } from 'node:crypto';
import type { EntityManager } from '@mikro-orm/postgresql';
import { z } from 'zod';
import { HttpError } from '../../http/errors.js';
import type { BlobStore } from '../files/blob-store.js';
import { attachFiles, detachGroupFiles, detachSplitFiles, detachSplitFilesExcept, removeFilesQuietly } from '../files/file-attach.js';
import type { EntitlementPort } from '../ports.js';
import { createGroupInvites, inviteDtos, noInviteEvents, type InviteEvents } from './member-invites.service.js';
import { noSplitEvents, type SplitEvents } from '../push/push.service.js';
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

export type SplitStep = 'open' | 'wait' | 'limit';

/** What the next save needs after `count` splits today: nothing, a countdown ticket, or Premium (#65). */
function splitStep(count: number, premium: boolean): SplitStep {
  if (premium || count < FREE_DAILY_SPLITS) return 'open';
  return count < FREE_DAILY_SPLITS_WITH_TICKET ? 'wait' : 'limit';
}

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
  updatedBy: string | null;
  occurredOn: string;
  createdAt: string;
  /** Moves on every edit and delete: a phone drops an answer older than one it already applied. */
  updatedAt: string;
  deleted: boolean;
  deletedBy: string | null;
  shares: { userId: string; paise: number }[];
  /** Photo file ids (`GET /files/:id`), oldest first. */
  fileIds: string[];
}

export interface SplitInput {
  groupId?: string | undefined;
  paise: number;
  note?: string | undefined;
  occurredOn?: string | undefined;
  fileIds?: string[] | undefined;
  payerUserId: string;
  shares: { userId: string; paise: number }[];
  ticket?: string | undefined;
  waited?: boolean | undefined;
  clientId?: string | undefined;
}

async function existingUserIds(em: EntityManager, ids: string[]): Promise<Set<string>> {
  const users = await em.find(UserSchema, { id: { $in: ids }, deletedAt: null });
  return new Set(users.map((u) => u.id));
}

async function memberIds(em: EntityManager, groupId: string): Promise<Set<string>> {
  const members = await rows(
    em,
    `select m.user_id from group_members m join groups g on g.id = m.group_id
      where m.group_id = ? and m.left_at is null and g.deleted_at is null`,
    [groupId],
  );
  return new Set(members.map((m) => m.user_id as string));
}

/** Which of `wanted` the caller is connected to: they share a current group, or accepted a connection. */
export async function connectedAmong(em: EntityManager, userId: string, wanted: string[]): Promise<Set<string>> {
  if (wanted.length === 0) return new Set();
  const marks = wanted.map(() => '?').join(', ');
  const viaGroups = await rows(
    em,
    `select distinct other.user_id from group_members me
       join group_members other on other.group_id = me.group_id
      where me.user_id = ? and me.left_at is null and other.left_at is null
        and not exists (select 1 from groups g where g.id = me.group_id and g.deleted_at is not null)
        and other.user_id in (${marks})`,
    [userId, ...wanted],
  );
  const viaConnections = await rows(
    em,
    `select case when user_a_id = ? then user_b_id else user_a_id end as user_id from connections
      where (user_a_id = ? and user_b_id in (${marks})) or (user_b_id = ? and user_a_id in (${marks}))`,
    [userId, userId, ...wanted, userId, ...wanted],
  );
  return new Set([...viaGroups, ...viaConnections].map((r) => r.user_id as string));
}

/**
 * Outside a group, a split or settlement needs the caller and every other person to share at
 * least one group, or to have accepted a connection (403 `not_connected`). Ids are only ever learned through
 * groups, lookups and invites, so honest use is unaffected; a stranger holding a leaked UUID cannot write
 * into someone's balances.
 */
async function requireConnected(em: EntityManager, userId: string, others: string[]): Promise<void> {
  const wanted = [...new Set(others.filter((id) => id !== userId))];
  if (wanted.length === 0) return;
  if ((await connectedAmong(em, userId, wanted)).size !== wanted.length) throw new HttpError(403, 'not_connected');
}

/** True when `id` is a live (not deleted) account. */
export async function liveUserExists(em: EntityManager, id: string): Promise<boolean> {
  return (await existingUserIds(em, [id])).has(id);
}

/** True while `userId` is in the group and the group is not deleted. */
export async function isCurrentMember(em: EntityManager, groupId: string, userId: string): Promise<boolean> {
  const found = await rows(
    em,
    `select 1 from group_members m join groups g on g.id = m.group_id
      where m.group_id = ? and m.user_id = ? and m.left_at is null and g.deleted_at is null`,
    [groupId, userId],
  );
  return found.length > 0;
}

/** Throws 404 unless `userId` is a current member of the group (object-level authz). */
export async function requireMember(em: EntityManager, groupId: string, userId: string): Promise<void> {
  if (!(await isCurrentMember(em, groupId, userId))) throw new HttpError(404, 'not_found');
}

/**
 * The creator is the only member at first; everyone in `memberUserIds` gets a pending invite (they join by
 * accepting, so no prior connection is needed). Invite hooks run after the group is saved.
 * A repeat of `clientId` (the reply was lost) answers with that group and invites nobody again.
 */
export async function createGroup(
  em: EntityManager,
  userId: string,
  name: string,
  memberUserIds: string[],
  photoFileId?: string,
  events: InviteEvents = noInviteEvents,
  clientId?: string,
) {
  const saved = async () => {
    if (clientId === undefined) return undefined;
    const earlier = await em.findOne(GroupSchema, { createdBy: userId, clientId });
    if (earlier === null) return undefined;
    const listed = (await listGroups(em, userId)).find((g) => g.id === earlier.id);
    // Deleted or left since: there is no group to hand back.
    if (listed === undefined) throw new HttpError(404, 'not_found');
    return listed;
  };
  const earlier = await saved();
  if (earlier !== undefined) return earlier;
  const invitees = [...new Set(memberUserIds)].filter((id) => id !== userId);
  if ((await existingUserIds(em, [userId, ...invitees])).size !== invitees.length + 1) throw new HttpError(400, 'invalid_members');
  let made;
  try {
    made = await em.transactional(async (tem) => {
      const created = tem.create(GroupSchema, { name, createdBy: userId, photoFileId: photoFileId ?? null, clientId: clientId ?? null } as never);
      tem.create(GroupMemberSchema, { group: created.id, user: userId } as never);
      await tem.flush();
      if (photoFileId !== undefined) await attachFiles(tem, userId, [photoFileId], { groupId: created.id });
      return { group: created, inviteIds: await createGroupInvites(tem, created.id, userId, invitees) };
    });
  } catch (err) {
    // Two tries at once: the unique index let one in, so answer with it.
    const winner = await saved();
    if (winner !== undefined) return winner;
    throw err;
  }
  const { group, inviteIds } = made;
  for (const invite of await inviteDtos(em, inviteIds)) await events.onInvite(invite);
  return { id: group.id, name, createdAt: group.createdAt.toISOString(), memberCount: 1, photoFileId: photoFileId ?? null };
}

export async function listGroups(em: EntityManager, userId: string) {
  const mine = await em.find(GroupMemberSchema, { user: userId, leftAt: null, group: { deletedAt: null } }, { populate: ['group'] });
  const counts = await rows(
    em,
    `select group_id, count(*) as n from group_members
      where left_at is null and group_id in (select group_id from group_members where user_id = ? and left_at is null)
      group by group_id`,
    [userId],
  );
  const sizes = new Map(counts.map((r) => [r.group_id as string, Number(r.n)]));
  return mine
    .map((m) => m.group)
    .sort((x, y) => y.createdAt.getTime() - x.createdAt.getTime())
    .map((g) => ({ id: g.id, name: g.name, createdAt: g.createdAt.toISOString(), memberCount: sizes.get(g.id)!, photoFileId: g.photoFileId ?? null }));
}

export async function getGroup(em: EntityManager, userId: string, groupId: string) {
  await requireMember(em, groupId, userId);
  const group = await em.findOneOrFail(GroupSchema, { id: groupId });
  const everyone = await rows(
    em,
    `select u.id, u.name, u.orb_hue, m.left_at from group_members m join users u on u.id = m.user_id
      where m.group_id = ? order by m.created_at, u.id`,
    [groupId],
  );
  const toMember = (r: Row) => ({ userId: r.id as string, name: r.name as string, orbHue: r.orb_hue as string });
  const pending = await rows(
    em,
    `select i.id, u.id as user_id, u.name, u.orb_hue from group_member_invites i join users u on u.id = i.invitee_id
      where i.group_id = ? and i.status = 'pending' and u.deleted_at is null order by i.created_at, i.id`,
    [groupId],
  );
  const page = await pageSplits(em, userId, { groupId, limit: GROUP_EXPENSES_LIMIT });
  return {
    id: group.id,
    name: group.name,
    createdAt: group.createdAt.toISOString(),
    photoFileId: group.photoFileId ?? null,
    members: everyone.filter((r) => r.left_at === null).map(toMember),
    // People who left, so the history can still name them. A deleted account has no membership left.
    formerMembers: everyone.filter((r) => r.left_at !== null).map(toMember),
    pendingInvites: pending.map((r) => ({ inviteId: r.id as string, userId: r.user_id as string, name: r.name as string, orbHue: r.orb_hue as string })),
    expenses: page.items,
    nextBefore: page.nextBefore,
    balances: await balances(em, userId, groupId),
  };
}

export interface GroupPatch {
  name?: string | undefined;
  photoFileId?: string | null | undefined;
}

/**
 * Any current member may rename the group or set its photo. The new photo must be the caller's own
 * unattached `group_photo` upload (400 `invalid_file`); the photo it replaces, or removes with `null`, is deleted.
 */
export async function updateGroup(em: EntityManager, blobs: BlobStore, userId: string, groupId: string, patch: GroupPatch) {
  await requireMember(em, groupId, userId);
  if (patch.name !== undefined) {
    // The route already trimmed and length-checked the name (1-60 chars).
    await em.execute('update groups set name = ?, updated_at = now() where id = ?', [patch.name, groupId] as never[]);
  }
  if (patch.photoFileId !== undefined) {
    const photoFileId = patch.photoFileId;
    const replaced = await em.transactional(async (tem) => {
      await lockLiveGroup(tem, groupId);
      const [current] = await rows(tem, 'select photo_file_id from groups where id = ?', [groupId]);
      const old = (current!.photo_file_id as string | null) ?? null;
      if (photoFileId !== null) await attachFiles(tem, userId, [photoFileId], { groupId });
      await tem.execute('update groups set photo_file_id = ?, updated_at = now() where id = ?', [photoFileId, groupId] as never[]);
      if (old === null || old === photoFileId) return [];
      await tem.execute('update files set group_id = null, updated_at = now() where id = ?', [old] as never[]);
      return [old];
    });
    await removeFilesQuietly(em, blobs, replaced);
  }
  return getGroup(em, userId, groupId);
}

/** Locks the group row so member changes in one group run one at a time; 404 when it is deleted. */
async function lockLiveGroup(tx: EntityManager, groupId: string): Promise<void> {
  const locked = await rows(tx, 'select 1 from groups where id = ? and deleted_at is null for update', [groupId]);
  if (locked.length === 0) throw new HttpError(404, 'not_found');
}

/**
 * Removes a member, or leaves when `memberId` is the caller. The member's net in the group must be
 * zero (409 `balance_not_settled`). The last current member leaving deletes the group.
 */
export async function removeMember(
  em: EntityManager,
  blobs: BlobStore,
  userId: string,
  groupId: string,
  memberId: string,
  now: Date,
): Promise<void> {
  const freed = await em.transactional(async (tx) => {
    await lockLiveGroup(tx, groupId);
    if (!(await isCurrentMember(tx, groupId, userId)) || !(await isCurrentMember(tx, groupId, memberId))) {
      throw new HttpError(404, 'not_found');
    }
    if ((await balances(tx, memberId, groupId)).length > 0) throw new HttpError(409, 'balance_not_settled');
    await tx.execute('update group_members set left_at = ?, updated_at = now() where group_id = ? and user_id = ?', [
      now.toISOString(),
      groupId,
      memberId,
    ] as never[]);
    if ((await memberIds(tx, groupId)).size > 0) return [];
    await tx.execute('update groups set deleted_at = ?, updated_at = now() where id = ?', [now.toISOString(), groupId] as never[]);
    return detachGroupFiles(tx, groupId);
  });
  await removeFilesQuietly(em, blobs, freed);
}

/** Any current member may delete a group once nobody owes anybody in it (409 `balance_not_settled`). */
export async function deleteGroup(em: EntityManager, blobs: BlobStore, userId: string, groupId: string, now: Date): Promise<void> {
  const freed = await em.transactional(async (tx) => {
    await lockLiveGroup(tx, groupId);
    await requireMember(tx, groupId, userId);
    for (const id of await memberIds(tx, groupId)) {
      if ((await balances(tx, id, groupId)).length > 0) throw new HttpError(409, 'balance_not_settled');
    }
    await tx.execute('update groups set deleted_at = ?, updated_at = now() where id = ?', [now.toISOString(), groupId] as never[]);
    return detachGroupFiles(tx, groupId);
  });
  await removeFilesQuietly(em, blobs, freed);
}

/** What `userId` owes each other person in the group. */
async function debts(em: EntityManager, userId: string, groupId: string): Promise<Map<string, number>> {
  const owed = (await exactBalances(em, userId, groupId)).filter((b) => b.netPaise < 0);
  return new Map(owed.map((b) => [b.userId, -b.netPaise]));
}

/**
 * Runs a money change in a transaction and undoes all of it (409) when someone who is out of one of `groupIds`
 * would owe a person there more than before (#209): they are told nothing about the group any more. Every
 * member of a deleted group is out of it. A deleted account has no membership row, so its own rules apply.
 *
 * The group rows are locked, in id order, until commit: changes in one group, and members leaving or
 * returning, run one at a time, so two changes that are each harmless cannot add up to a debt.
 */
async function sparingThoseOut(tx: EntityManager, groupIds: (string | null | undefined)[], change: () => Promise<unknown>): Promise<void> {
  const before: { groupId: string; code: string; userId: string; owes: Map<string, number> }[] = [];
  for (const groupId of [...new Set(groupIds)].filter((id) => typeof id === 'string').sort()) {
    const [group] = await rows(tx, 'select deleted_at from groups where id = ? for update', [groupId]);
    const closed = Boolean(group?.deleted_at);
    const out = await rows(tx, `select user_id from group_members where group_id = ?${closed ? '' : ' and left_at is not null'}`, [groupId]);
    const code = closed ? 'deleted_group_owes' : 'left_member_owes';
    for (const r of out) {
      const userId = r.user_id as string;
      before.push({ groupId, code, userId, owes: await debts(tx, userId, groupId) });
    }
  }
  await change();
  await tx.flush();
  for (const { groupId, code, userId, owes } of before) {
    for (const [other, paise] of await debts(tx, userId, groupId)) {
      if (paise > (owes.get(other) ?? 0)) throw new HttpError(409, code);
    }
  }
}

const GROUP_EXPENSES_LIMIT = 20;
/** created_at is cut to milliseconds (the cursor precision) in both the sort and the keyset predicate. */
const SPLIT_ORDER = "s.occurred_on desc, date_trunc('milliseconds', s.created_at) desc, s.id desc";

/** Splits as DTOs (deleted ones too), in the order of `ids`. */
async function toSplitDtos(em: EntityManager, ids: string[]): Promise<SplitDto[]> {
  if (ids.length === 0) return [];
  const marks = ids.map(() => '?').join(', ');
  const found = await rows(
    em,
    `select s.id, s.group_id, s.paise, s.note, s.payer_id, s.created_by_id, s.updated_by_id, s.deleted_by_id,
            s.deleted_at, s.created_at, s.updated_at, to_char(s.occurred_on, 'YYYY-MM-DD') as occurred_on
       from splits s where s.id in (${marks})`,
    ids,
  );
  const shares = await rows(em, `select split_id, user_id, paise from split_shares where split_id in (${marks}) order by created_at, user_id`, ids);
  const files = await rows(em, `select id, split_id from files where split_id in (${marks}) order by position, created_at, id`, ids);
  const byId = new Map(found.map((r) => [r.id as string, r]));
  return ids.map((id) => {
    const r = byId.get(id)!;
    return {
      id,
      groupId: (r.group_id as string | null) ?? null,
      paise: r.paise as number,
      note: (r.note as string | null) ?? null,
      payerUserId: r.payer_id as string,
      createdBy: r.created_by_id as string,
      updatedBy: (r.updated_by_id as string | null) ?? null,
      occurredOn: r.occurred_on as string,
      createdAt: new Date(r.created_at as string).toISOString(),
      updatedAt: new Date(r.updated_at as string).toISOString(),
      deleted: r.deleted_at !== null,
      deletedBy: (r.deleted_by_id as string | null) ?? null,
      shares: shares.filter((x) => x.split_id === id).map((x) => ({ userId: x.user_id as string, paise: x.paise as number })),
      fileIds: files.filter((x) => x.split_id === id).map((x) => x.id as string),
    };
  });
}

/** SQL (3 params: caller x3) true when the caller may see split alias `s`: group member, or payer / share-holder. */
const VISIBLE_SQL = `(case when s.group_id is not null
    then exists (select 1 from group_members gm join groups vg on vg.id = gm.group_id
      where gm.group_id = s.group_id and gm.user_id = ? and gm.left_at is null and vg.deleted_at is null)
    else (s.payer_id = ? or exists (select 1 from split_shares vs where vs.split_id = s.id and vs.user_id = ?)) end)`;

/** True when the caller may see the split (any state). Task 3 reuses it for split files. */
export async function canSeeSplit(em: EntityManager, userId: string, splitId: string): Promise<boolean> {
  const found = await rows(em, `select 1 from splits s where s.id = ? and ${VISIBLE_SQL}`, [splitId, userId, userId, userId]);
  return found.length > 0;
}

export async function getSplit(em: EntityManager, userId: string, splitId: string): Promise<SplitDto> {
  if (!(await canSeeSplit(em, userId, splitId))) throw new HttpError(404, 'not_found');
  return (await toSplitDtos(em, [splitId]))[0]!;
}

interface SplitQuery {
  groupId?: string | undefined;
  withUserId?: string | undefined;
  before?: string | undefined;
  limit: number;
}

function parseBefore(before: string): [string, string, string] {
  const m = /^(\d{4}-\d{2}-\d{2})\|([^|]+)\|([^|]+)$/.exec(before);
  if (m === null || Number.isNaN(Date.parse(m[2]!)) || !z.uuid().safeParse(m[3]).success) throw new HttpError(400, 'bad_request');
  return [m[1]!, m[2]!, m[3]!];
}

/** Non-deleted splits the caller can see, newest first, one page. */
async function pageSplits(em: EntityManager, userId: string, q: SplitQuery): Promise<{ items: SplitDto[]; nextBefore: string | null }> {
  let where = `s.deleted_at is null and ${VISIBLE_SQL}`;
  const params: unknown[] = [userId, userId, userId];
  if (q.groupId !== undefined) {
    where += ' and s.group_id = ?';
    params.push(q.groupId);
  }
  if (q.withUserId !== undefined) {
    // Both the caller and the other person must be payer or share-holder (a group member who is in neither does not count).
    const involves = (alias: string) =>
      `(s.payer_id = ? or exists (select 1 from split_shares ${alias} where ${alias}.split_id = s.id and ${alias}.user_id = ?))`;
    where += ` and ${involves('ws')} and ${involves('wc')}`;
    params.push(q.withUserId, q.withUserId, userId, userId);
  }
  if (q.before !== undefined) {
    where += " and (s.occurred_on, date_trunc('milliseconds', s.created_at), s.id) < (?::date, ?::timestamptz, ?::uuid)";
    params.push(...parseBefore(q.before));
  }
  const found = await rows(em, `select s.id from splits s where ${where} order by ${SPLIT_ORDER} limit ?`, [...params, q.limit]);
  const items = await toSplitDtos(em, found.map((r) => r.id as string));
  const last = items[items.length - 1];
  return {
    items,
    nextBefore: last !== undefined && items.length === q.limit ? `${last.occurredOn}|${last.createdAt}|${last.id}` : null,
  };
}

export async function listSplits(em: EntityManager, userId: string, q: SplitQuery) {
  if (q.groupId !== undefined) await requireMember(em, q.groupId, userId);
  return pageSplits(em, userId, q);
}

/** The least a split, or what one person owes from it, can be (#257). */
const MIN_SPLIT_PAISE = 100;

/** Under 50 paise a balance reads "₹0" in the app, so nobody is told of it (#257). */
const isOpen = (paise: number): boolean => Math.abs(paise) >= 50;

/** What people are shown, and what stops them leaving a group: `exactBalances` without the ones that read "₹0". */
export async function balances(em: EntityManager, userId: string, groupId?: string): Promise<Balance[]> {
  return (await exactBalances(em, userId, groupId)).filter((b) => isOpen(b.netPaise));
}

/**
 * Net per counterpart, from `userId`'s view: positive = they owe `userId`.
 * Group balances (`groupId` set) use that group's splits and settlements only.
 */
async function exactBalances(em: EntityManager, userId: string, groupId?: string): Promise<Balance[]> {
  const scope = groupId === undefined ? '' : ' and s.group_id = ?';
  const scopeParams = groupId === undefined ? [] : [groupId];
  const gs = groupId === undefined ? '' : ' and group_id = ?';
  const settlements = `union all select with_user_id, case direction when 'paid' then paise else -paise end from settlements where deleted_at is null and user_id = ?${gs}
         union all select user_id, case direction when 'paid' then -paise else paise end from settlements where deleted_at is null and with_user_id = ?${gs}`;
  const params = [userId, userId, ...scopeParams, userId, userId, ...scopeParams, userId, ...scopeParams, userId, ...scopeParams];
  const result = await rows(
    em,
    `select t.other_id, sum(t.net) as net, u.name, u.orb_hue
       from (
         select ss.user_id as other_id, ss.paise as net from split_shares ss join splits s on s.id = ss.split_id
          where s.deleted_at is null and s.payer_id = ? and ss.user_id <> ?${scope}
         union all
         select s.payer_id, -ss.paise from split_shares ss join splits s on s.id = ss.split_id
          where s.deleted_at is null and ss.user_id = ? and s.payer_id <> ?${scope}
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

export interface BalancePart {
  groupId: string | null;
  groupName: string | null;
  netPaise: number;
}
export interface BalanceBreakdown {
  userId: string;
  name: string;
  orbHue: string;
  netPaise: number;
  parts: BalancePart[];
}

/**
 * `exactBreakdown` without what reads "₹0" (#257): small parts go, a small total is zero, and a person with
 * neither is left out. Someone whose small parts add up to a real amount keeps them.
 */
export async function balanceBreakdown(em: EntityManager, userId: string): Promise<BalanceBreakdown[]> {
  return (await exactBreakdown(em, userId)).flatMap((person) => {
    const open = isOpen(person.netPaise);
    const parts = person.parts.filter((p) => isOpen(p.netPaise));
    if (parts.length === 0) return open ? [person] : [];
    return [{ ...person, netPaise: open ? person.netPaise : 0, parts }];
  });
}

/**
 * Net per counterpart (deleted accounts included, as in `exactBalances()`) split into parts: one per group, plus one (`groupId: null`) for splits and
 * settlements outside any group. Positive = they owe `userId`. Zero parts are dropped, but a person whose
 * open parts add up to zero stays (they can still be settled). Deleted groups keep their part (the debt is
 * real). People are sorted by |net| desc; parts oldest group first, outside groups last: the order a
 * settle-up pays them down (`divideSettleUp`).
 */
async function exactBreakdown(em: EntityManager, userId: string): Promise<BalanceBreakdown[]> {
  const result = await rows(
    em,
    `select t.other_id, t.group_id, g.name as group_name, sum(t.net) as net, u.name, u.orb_hue
       from (
         select ss.user_id as other_id, s.group_id, ss.paise as net from split_shares ss join splits s on s.id = ss.split_id
          where s.deleted_at is null and s.payer_id = ? and ss.user_id <> ?
         union all
         select s.payer_id, s.group_id, -ss.paise from split_shares ss join splits s on s.id = ss.split_id
          where s.deleted_at is null and ss.user_id = ? and s.payer_id <> ?
         union all select with_user_id, group_id, case direction when 'paid' then paise else -paise end from settlements where deleted_at is null and user_id = ?
         union all select user_id, group_id, case direction when 'paid' then -paise else paise end from settlements where deleted_at is null and with_user_id = ?
       ) t join users u on u.id = t.other_id
       left join groups g on g.id = t.group_id
      group by t.other_id, t.group_id, g.name, g.created_at, u.name, u.orb_hue
     having sum(t.net) <> 0
      order by u.name, t.other_id, g.created_at nulls last, t.group_id`,
    [userId, userId, userId, userId, userId, userId],
  );
  const people = new Map<string, BalanceBreakdown>();
  for (const r of result) {
    const id = r.other_id as string;
    const person = people.get(id) ?? { userId: id, name: r.name as string, orbHue: r.orb_hue as string, netPaise: 0, parts: [] };
    const net = Number(r.net);
    person.netPaise += net;
    person.parts.push({ groupId: (r.group_id as string | null) ?? null, groupName: (r.group_name as string | null) ?? null, netPaise: net });
    people.set(id, person);
  }
  return [...people.values()].sort((a, b) => Math.abs(b.netPaise) - Math.abs(a.netPaise));
}

export async function splitsToday(em: EntityManager, userId: string, day: string): Promise<number> {
  const found = await rows(em, 'select count from split_counters where user_id = ? and day = ?', [userId, day]);
  return found.length === 0 ? 0 : Number(found[0]!.count);
}

/** Advice for the app before it shows the split form (read-only; saving still enforces the limit). */
export async function splitAllowance(em: EntityManager, userId: string, entitlements: EntitlementPort, now: Date) {
  const count = await splitsToday(em, userId, istDay(now));
  return { step: splitStep(count, await entitlements.isPremium(em, userId, now)), splitsToday: count };
}

export async function issueTicket(em: EntityManager, userId: string, now: Date) {
  const day = istDay(now);
  // Opportunistic purge: tickets only matter on their own IST day.
  await em.execute('delete from split_tickets where day < ?', [day] as never[]);
  const ticket = em.create(SplitTicketSchema, { user: userId, day, issuedAt: now } as never);
  await em.flush();
  return { ticket: ticket.id, issuedAt: now.toISOString(), splitsToday: await splitsToday(em, userId, day) };
}

const EARLIEST_DAY = '2000-01-01';

/** `occurredOn` must be a real calendar day from 2000-01-01 to IST tomorrow (clock skew slack). */
function validateOccurredOn(day: string, now: Date): void {
  const at = new Date(`${day}T00:00:00Z`).getTime();
  const real = /^\d{4}-\d{2}-\d{2}$/.test(day) && !Number.isNaN(at) && new Date(at).toISOString().slice(0, 10) === day;
  if (!real || day < EARLIEST_DAY || day > istDay(new Date(now.getTime() + 24 * 60 * 60 * 1000))) {
    throw new HttpError(400, 'bad_request');
  }
}

/**
 * `already` are people who were in the split before an edit: they were checked when it was saved, so a person
 * who has since left the group or deleted their account does not block editing the split.
 */
async function validateParticipants(em: EntityManager, userId: string, input: SplitInput, already: Set<string> = new Set(), kept: Map<string, number> = new Map()): Promise<void> {
  const shareIds = input.shares.map((s) => s.userId);
  if (new Set(shareIds).size !== shareIds.length) throw new HttpError(400, 'duplicate_share');
  if (input.shares.reduce((sum, s) => sum + s.paise, 0) !== input.paise) throw new HttpError(400, 'shares_mismatch');
  // The payer owes nobody, so their own share can be any size. An older small share may stay as it was.
  const owed = input.shares.filter((s) => s.userId !== input.payerUserId && s.paise > 0);
  if (owed.some((s) => s.paise < MIN_SPLIT_PAISE && kept.get(s.userId) !== s.paise) || (kept.size === 0 && input.paise < MIN_SPLIT_PAISE)) throw new HttpError(400, 'split_too_small');
  const participants = [...new Set([input.payerUserId, ...shareIds])];
  const added = participants.filter((id) => !already.has(id));
  if (input.groupId === undefined) {
    // Outside a group the caller must be in the split; in a group any member may record it (#171).
    if (!participants.includes(userId)) throw new HttpError(400, 'not_a_participant');
    if ((await existingUserIds(em, added)).size !== added.length) throw new HttpError(400, 'invalid_members');
    await requireConnected(em, userId, added);
    return;
  }
  await requireMember(em, input.groupId, userId);
  const members = await memberIds(em, input.groupId);
  if (!added.every((id) => members.has(id))) throw new HttpError(400, 'invalid_members');
}

/**
 * Saves at most once per creator and `clientId`: a retry of a form whose reply was lost gets the first
 * result, with nothing saved, counted or pushed again. The read answers a later retry before any check that
 * may have changed since (daily limit, membership). Two requests that both pass it are settled by the unique
 * index: the loser's transaction rolls back and it reads the winner's row. The same id with other content is
 * refused (409 `client_id_reused`, with `settlementId` for a settle-up), so an edited form is neither saved
 * twice nor answered with the old one.
 */
async function saveOnce<T>(
  em: EntityManager,
  table: 'splits' | 'settlements',
  creatorColumn: 'created_by_id' | 'user_id',
  userId: string,
  clientId: string | undefined,
  content: unknown[],
  read: (id: string) => Promise<T>,
  create: (stamp: { clientId: string | null; clientHash: string | null }) => Promise<T>,
): Promise<T> {
  if (clientId === undefined) return create({ clientId: null, clientHash: null });
  const clientHash = createHash('sha256').update(JSON.stringify(content)).digest('hex');
  const saved = async (): Promise<T | undefined> => {
    const [r] = await rows(em, `select id, client_hash from ${table} where ${creatorColumn} = ? and client_id = ?`, [userId, clientId]);
    if (r === undefined) return undefined;
    // The row is the caller's own (`creatorColumn`), so naming a settle-up tells nobody else anything.
    if (r.client_hash !== clientHash) throw new HttpError(409, 'client_id_reused', table === 'settlements' ? { settlementId: r.id } : {});
    return read(r.id as string);
  };
  const earlier = await saved();
  if (earlier !== undefined) return earlier;
  try {
    return await create({ clientId, clientHash });
  } catch (err) {
    const winner = await saved();
    if (winner !== undefined) return winner;
    throw err;
  }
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
  events: SplitEvents = noSplitEvents,
): Promise<SplitDto> {
  // What the form sent, before any default; the countdown ticket is not content.
  const content = [
    input.groupId ?? null,
    input.paise,
    input.payerUserId,
    sharesKey(input.shares),
    input.note ?? null,
    input.occurredOn ?? null,
    input.fileIds ?? [],
  ];
  return saveOnce(em, 'splits', 'created_by_id', userId, input.clientId, content, (id) => getSplit(em, userId, id), (stamp) =>
    insertSplit(em, userId, input, stamp, entitlements, now, events),
  );
}

async function insertSplit(
  em: EntityManager,
  userId: string,
  input: SplitInput,
  stamp: { clientId: string | null; clientHash: string | null },
  entitlements: EntitlementPort,
  now: Date,
  events: SplitEvents,
): Promise<SplitDto> {
  const occurredOn = input.occurredOn ?? istDay(now);
  validateOccurredOn(occurredOn, now);
  await validateParticipants(em, userId, input);
  const premium = await entitlements.isPremium(em, userId, now);
  const day = istDay(now);
  const created = await em.transactional(async (tem) => {
    await tem.execute(
      `insert into split_counters (id, created_at, updated_at, user_id, day, count)
       values (?, now(), now(), ?, ?, 0) on conflict (user_id, day) do nothing`,
      [crypto.randomUUID(), userId, day] as never[],
    );
    const locked = await rows(tem, 'select count from split_counters where user_id = ? and day = ? for update', [userId, day]);
    const count = Number(locked[0]!.count);
    const step = splitStep(count, premium);
    if (step === 'limit') throw new HttpError(402, 'split_limit', { splitsToday: count });
    if (step === 'wait') await consumeTicket(tem, userId, day, input, now, count);
    let split!: { id: string };
    await sparingThoseOut(tem, [input.groupId], async () => {
      split = tem.create(SplitSchema, {
        group: input.groupId ?? null,
        createdBy: userId,
        payer: input.payerUserId,
        paise: input.paise,
        note: input.note ?? null,
        occurredOn,
        ...stamp,
      } as never);
      for (const s of input.shares) tem.create(SplitShareSchema, { split: split.id, user: s.userId, paise: s.paise } as never);
    });
    await attachFiles(tem, userId, input.fileIds ?? [], { splitId: split.id });
    await tem.execute('update split_counters set count = count + 1, updated_at = now() where user_id = ? and day = ?', [userId, day] as never[]);
    return (await toSplitDtos(tem, [split.id]))[0]!;
  });
  await events.split(em, 'added', created.id, userId);
  return created;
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

async function everMember(em: EntityManager, groupId: string, userId: string): Promise<boolean> {
  return (await rows(em, 'select 1 from group_members where group_id = ? and user_id = ?', [groupId, userId])).length > 0;
}

/**
 * Whether `userId` may record a settle-up with `withUserId` in the group: they are in it, and the other person is
 * or was. A person who left can still be settled with, so old debts can be cleared; `closing` pays down a
 * deleted account, which has no membership.
 */
async function maySettleIn(em: EntityManager, groupId: string, userId: string, withUserId: string, closing: boolean): Promise<boolean> {
  const members = await memberIds(em, groupId);
  return members.has(userId) && (closing || members.has(withUserId) || (await everMember(em, groupId, withUserId)));
}

export interface SettlementDto {
  id: string;
  groupId: string | null;
  /** Who paid and who received the money. */
  fromUserId: string;
  toUserId: string;
  /** The other person, from the caller's view; null when the caller is not in the settlement (a group mate). */
  withUserId: string | null;
  /** From the caller's view; null when the caller is not in the settlement. */
  direction: 'paid' | 'received' | null;
  paise: number;
  occurredOn: string;
  note: string | null;
  createdBy: string;
  createdAt: string;
  deleted: boolean;
  /** Set when one settle-up was divided over several groups: every row of it has it, and it is the id of one. */
  settleUpId: string | null;
}

export interface SettlementInput {
  withUserId: string;
  paise: number;
  direction: 'paid' | 'received';
  groupId?: string | undefined;
  occurredOn?: string | undefined;
  note?: string | undefined;
  clientId?: string | undefined;
}

/**
 * `whole_net` is set only on the row that stands for a divided settle-up (its id is the `settle_up_id`):
 * the money of all its rows together, positive when the recorder paid.
 */
const SETTLEMENT_COLUMNS = `id, user_id, with_user_id, group_id, settle_up_id, direction, paise, note, deleted_at, created_at, to_char(occurred_on, 'YYYY-MM-DD') as occurred_on,
  (select sum(case p.direction when 'paid' then p.paise else -p.paise end) from settlements p where p.settle_up_id = settlements.id) as whole_net`;

/**
 * One settlement row as `userId` sees it. With `whole`, a party sees the row that stands for a divided
 * settle-up as that settle-up: the money that moved, in no group.
 */
function settlementDto(userId: string, r: Record<string, unknown>, whole: boolean): SettlementDto {
  const recorder = r.user_id as string;
  const other = r.with_user_id as string;
  const party = recorder === userId || other === userId;
  const net = whole && party && r.whole_net !== null ? Number(r.whole_net) : null;
  const direction = net === null ? (r.direction as 'paid' | 'received') : net < 0 ? 'received' : 'paid';
  return {
    id: r.id as string,
    groupId: net === null ? ((r.group_id as string | null) ?? null) : null,
    fromUserId: direction === 'paid' ? recorder : other,
    toUserId: direction === 'paid' ? other : recorder,
    withUserId: party ? (recorder === userId ? other : recorder) : null,
    direction: !party ? null : recorder === userId ? direction : direction === 'paid' ? 'received' : 'paid',
    paise: net === null ? (r.paise as number) : Math.abs(net),
    occurredOn: r.occurred_on as string,
    note: (r.note as string | null) ?? null,
    createdBy: recorder,
    createdAt: new Date(r.created_at as string).toISOString(),
    deleted: r.deleted_at !== null,
    settleUpId: (r.settle_up_id as string | null) ?? null,
  };
}

/**
 * One settlement, deleted ones included (so a phone can tell its link is stale). A party sees it, and so does a
 * current member of its group; anyone else gets a 404. The id of a divided settle-up gives a party the whole of it.
 */
export async function getSettlement(em: EntityManager, userId: string, id: string): Promise<SettlementDto> {
  const [r] = await rows(em, `select ${SETTLEMENT_COLUMNS} from settlements where id = ?`, [id]);
  if (r === undefined) throw new HttpError(404, 'not_found');
  const groupId = (r.group_id as string | null) ?? null;
  const party = r.user_id === userId || r.with_user_id === userId;
  if (!party && (groupId === null || !(await memberIds(em, groupId)).has(userId))) throw new HttpError(404, 'not_found');
  return settlementDto(userId, r, true);
}

/**
 * Divides a settle-up made outside any group over the parts of the pair's balance (`exactBreakdown` order).
 * `money` and the result are signed like a part's net: positive pays down what they owe the caller. A result
 * entry per scope that moves (`null` is outside groups); the entries add up to `money`.
 *
 * - The whole total or more (in its direction, or no money for a total that reads as zero): every part closes, the ones that point the
 *   other way too, so their entries have the opposite direction. What is paid beyond the total stays outside groups.
 * - Less, or against the total: only parts that point the same way as the money are paid down, in order, and
 *   what is left over stays outside groups.
 */
function divideSettleUp(parts: BalancePart[], money: number): [string | null, number][] {
  const total = parts.reduce((sum, p) => sum + p.netPaise, 0);
  const moves = new Map<string | null, number>();
  const move = (groupId: string | null, paise: number) => moves.set(groupId, (moves.get(groupId) ?? 0) + paise);
  if (money === 0 || (money * total >= 0 && Math.abs(money) >= Math.abs(total))) {
    for (const p of parts) move(p.groupId, p.netPaise);
    move(null, money - total);
  } else {
    const way = Math.sign(money);
    let left = Math.abs(money);
    for (const p of parts.filter((x) => Math.sign(x.netPaise) === way)) {
      const paid = Math.min(left, Math.abs(p.netPaise));
      move(p.groupId, way * paid);
      left -= paid;
    }
    move(null, way * left);
  }
  return [...moves].filter(([, paise]) => paise !== 0);
}

/**
 * A settle-up in a group is one row there. One without a group (Overview) settles the pair's whole balance, so
 * it is divided over the parts that make it up, one row each; `paise` 0 cancels parts that add up to nothing.
 */
export async function createSettlement(
  em: EntityManager,
  userId: string,
  input: SettlementInput,
  now: Date,
  events: SplitEvents = noSplitEvents,
): Promise<SettlementDto> {
  const note = input.note?.trim() || null;
  const content = [input.withUserId, input.paise, input.direction, input.groupId ?? null, input.occurredOn ?? null, note];
  return saveOnce(em, 'settlements', 'user_id', userId, input.clientId, content, (id) => getSettlement(em, userId, id), (stamp) =>
    insertSettlement(em, userId, input, note, stamp, now, events),
  );
}

async function insertSettlement(
  em: EntityManager,
  userId: string,
  input: SettlementInput,
  note: string | null,
  stamp: { clientId: string | null; clientHash: string | null },
  now: Date,
  events: SplitEvents,
): Promise<SettlementDto> {
  const { withUserId, paise, direction, groupId } = input;
  const occurredOn = input.occurredOn ?? istDay(now);
  validateOccurredOn(occurredOn, now);
  // One transaction: the rows of a settle-up are saved together or not at all.
  const id = await em.transactional(async (tem) => {
    // One settle-up per pair at a time: the next one reads what this one closed.
    await tem.execute('select pg_advisory_xact_lock(hashtextextended(?, 0))', [[userId, withUserId].sort().join(':')] as never[]);
    const parts =
      groupId === undefined ? ((await exactBreakdown(tem, userId)).find((p) => p.userId === withUserId)?.parts ?? []) : [];
    const open =
      groupId === undefined
        ? parts.reduce((sum, p) => sum + p.netPaise, 0)
        : ((await exactBalances(tem, userId, groupId)).find((b) => b.userId === withUserId)?.netPaise ?? 0);
    // No money only to cancel parts that add up to nothing. A few paise outside groups alone have nothing to move.
    if (paise === 0 && (isOpen(open) || !parts.some((p) => p.groupId !== null))) throw new HttpError(400, 'bad_request');
    const money = direction === 'received' ? paise : -paise;
    // The right direction and at most what is open.
    const paysDown = money * open >= 0 && Math.abs(money) <= Math.abs(open);
    // A deleted account can only be paid down (#40): deletion removed its memberships and connections, so the
    // open balance is what allows the write, and nothing new can be owed by or to it.
    const closing = paysDown && !(await liveUserExists(tem, withUserId));
    if (groupId !== undefined && !(await maySettleIn(tem, groupId, userId, withUserId, closing))) throw new HttpError(403, 'forbidden');
    if (!closing) {
      if (withUserId === userId || !(await liveUserExists(tem, withUserId))) throw new HttpError(400, 'invalid_members');
      // Paying down an open balance needs no connection: someone who left a shared group still owes.
      if (groupId === undefined && !paysDown) await requireConnected(tem, userId, [withUserId]);
    }
    const moves: [string | null, number][] = groupId === undefined ? divideSettleUp(parts, money) : [[groupId, money]];
    const leadId = crypto.randomUUID();
    const settleUpId = moves.length > 1 ? leadId : null;
    await sparingThoseOut(tem, moves.map(([group]) => group), async () => {
      for (const [i, [group, moved]] of moves.entries()) {
        tem.create(SettlementSchema, {
          ...(i === 0 ? { id: leadId, ...stamp } : {}),
          settleUpId,
          user: userId,
          withUser: withUserId,
          group,
          paise: Math.abs(moved),
          // Money that pays down what they owe was received; the other way it was paid.
          direction: moved > 0 ? 'received' : 'paid',
          occurredOn,
          note,
        } as never);
      }
    });
    return leadId;
  });
  await events.settlement(em, userId, withUserId, paise, groupId);
  return getSettlement(em, userId, id);
}

interface SettlementQuery {
  groupId?: string | undefined;
  withUserId?: string | undefined;
  before?: string | undefined;
  limit: number;
}

/**
 * Non-deleted settlements, newest first, one page. A group's list needs current membership and holds every
 * settlement in the group; `withUserId` lists only those between the caller and that person. Without a group, a
 * divided settle-up is listed once, as a whole.
 */
export async function listSettlements(
  em: EntityManager,
  userId: string,
  q: SettlementQuery,
): Promise<{ items: SettlementDto[]; nextBefore: string | null }> {
  if (q.groupId !== undefined) await requireMember(em, q.groupId, userId);
  let where = 'deleted_at is null';
  const params: unknown[] = [];
  if (q.groupId !== undefined) {
    where += ' and group_id = ?';
    params.push(q.groupId);
  } else {
    // One entry per settle-up. Its other rows show only if the one standing for it is gone (its group was removed).
    where +=
      ' and (settle_up_id is null or settle_up_id = id or not exists (select 1 from settlements l where l.id = settlements.settle_up_id))';
  }
  if (q.withUserId !== undefined) {
    where += ' and ((user_id = ? and with_user_id = ?) or (user_id = ? and with_user_id = ?))';
    params.push(userId, q.withUserId, q.withUserId, userId);
  }
  if (q.before !== undefined) {
    where += " and (occurred_on, date_trunc('milliseconds', created_at), id) < (?::date, ?::timestamptz, ?::uuid)";
    params.push(...parseBefore(q.before));
  }
  const found = await rows(
    em,
    `select ${SETTLEMENT_COLUMNS} from settlements where ${where} order by occurred_on desc, date_trunc('milliseconds', created_at) desc, id desc limit ?`,
    [...params, q.limit],
  );
  const items = found.map((r) => settlementDto(userId, r, q.groupId === undefined));
  const last = items[items.length - 1];
  return {
    items,
    nextBefore: last !== undefined && items.length === q.limit ? `${last.occurredOn}|${last.createdAt}|${last.id}` : null,
  };
}

/**
 * Soft delete by the recorder or the other person; anyone else, a missing or an already deleted one is a 404.
 * Deleting any row of a divided settle-up removes all of it: it was one payment.
 */
export async function deleteSettlement(
  em: EntityManager,
  userId: string,
  id: string,
  now: Date,
  events: SplitEvents = noSplitEvents,
): Promise<void> {
  const [found] = await rows(
    em,
    'select coalesce(settle_up_id, id) as settle_up from settlements where id = ? and (user_id = ? or with_user_id = ?)',
    [id, userId, userId],
  );
  if (found === undefined) throw new HttpError(404, 'not_found');
  const settleUp = found.settle_up as string;
  const done = await em.transactional(async (tem) => {
    const groups = await rows(tem, 'select group_id from settlements where id = ? or settle_up_id = ?', [settleUp, settleUp]);
    let deleted: Row[] = [];
    await sparingThoseOut(tem, groups.map((g) => g.group_id as string | null), async () => {
      deleted = await rows(
        tem,
        `update settlements set deleted_at = ?, deleted_by_id = ?, updated_at = now()
          where deleted_at is null and (id = ? or settle_up_id = ?)
          returning user_id, with_user_id, direction, paise, group_id`,
        [now.toISOString(), userId, settleUp, settleUp],
      );
      if (deleted.length === 0) throw new HttpError(404, 'not_found');
    });
    return deleted;
  });
  const r = done[0]!;
  const counterpart = (r.user_id === userId ? r.with_user_id : r.user_id) as string;
  const paise = Math.abs(done.reduce((sum, x) => sum + (x.direction === 'paid' ? 1 : -1) * (x.paise as number), 0));
  const groupId = done.length === 1 ? ((r.group_id as string | null) ?? undefined) : undefined;
  // The id the settle-up was saved under: the one a phone linked its payment to.
  await events.settlementDeleted(em, userId, counterpart, settleUp, paise, groupId);
}

export interface SplitPatch {
  paise?: number | undefined;
  shares?: { userId: string; paise: number }[] | undefined;
  payerUserId?: string | undefined;
  note?: string | null | undefined;
  occurredOn?: string | undefined;
  fileIds?: string[] | undefined;
}

const sharesKey = (shares: { userId: string; paise: number }[]) =>
  shares
    .map((x) => `${x.userId}:${x.paise}`)
    .sort()
    .join(',');

function moneyChanged(
  split: { paise: number; payer: { id: string } },
  current: { userId: string; paise: number }[],
  next: { paise: number; payerUserId: string; shares: { userId: string; paise: number }[] },
): boolean {
  return next.paise !== split.paise || next.payerUserId !== split.payer.id || sharesKey(next.shares) !== sharesKey(current);
}

/**
 * Any person who may see a live split may edit it (#171). Never touches `split_counters`:
 * only creates count against the free daily limit.
 */
export async function updateSplit(
  em: EntityManager,
  blobs: BlobStore,
  userId: string,
  splitId: string,
  patch: SplitPatch,
  now: Date,
  events: SplitEvents = noSplitEvents,
): Promise<SplitDto> {
  if ((patch.paise === undefined) !== (patch.shares === undefined)) throw new HttpError(400, 'bad_request');
  if (patch.occurredOn !== undefined) validateOccurredOn(patch.occurredOn, now);
  if (!(await canSeeSplit(em, userId, splitId))) throw new HttpError(404, 'not_found');
  // An edit that changes nothing is not an edit: no updatedBy, no push.
  if (Object.values(patch).every((v) => v === undefined)) return (await toSplitDtos(em, [splitId]))[0]!;
  const { detached, groupId, before } = await em.transactional(async (tem) => {
    // Lock the row first and read it after: what a concurrent edit just saved is what this one changes, so
    // the shares always add up to the amount. It also refuses to edit a split deleted meanwhile.
    const locked = await rows(tem, 'select deleted_at from splits where id = ? for update', [splitId]);
    if (locked[0]!.deleted_at !== null) throw new HttpError(404, 'not_found');
    const row = await tem.findOneOrFail(SplitSchema, { id: splitId }, { refresh: true });
    const groupId = row.group?.id;
    const current = (await tem.find(SplitShareSchema, { split: splitId }, { refresh: true })).map((x) => ({ userId: x.user.id, paise: x.paise }));
    const before = new Set([row.payer.id, ...current.map((x) => x.userId)]);
    const next = {
      groupId,
      paise: patch.paise ?? row.paise,
      payerUserId: patch.payerUserId ?? row.payer.id,
      shares: patch.shares ?? current,
    };
    // Only a real change to the money or the people is validated: a note or photo edit always goes through.
    if (moneyChanged(row, current, next)) {
      const kept = next.payerUserId === row.payer.id && next.paise === row.paise ? new Map(current.map((x) => [x.userId, x.paise])) : undefined;
      await validateParticipants(tem, userId, next, before, kept);
    }
    await sparingThoseOut(tem, [groupId], async () => {
      if (patch.paise !== undefined) row.paise = patch.paise;
      if (patch.payerUserId !== undefined) row.payer = tem.getReference(UserSchema, patch.payerUserId);
      if (patch.note !== undefined) row.note = patch.note;
      if (patch.occurredOn !== undefined) row.occurredOn = patch.occurredOn;
      row.updatedBy = tem.getReference(UserSchema, userId);
      // Set by hand: a change to the shares alone leaves the split row's own columns as they were.
      row.updatedAt = new Date();
      if (patch.shares !== undefined) {
        await tem.nativeDelete(SplitShareSchema, { split: splitId });
        for (const sh of patch.shares) tem.create(SplitShareSchema, { split: splitId, user: sh.userId, paise: sh.paise } as never);
      }
    });
    // `fileIds` sets the photo set exactly: new ones attach, the ones left out are detached and deleted after commit.
    if (patch.fileIds === undefined) return { detached: [], groupId, before };
    await attachFiles(tem, userId, patch.fileIds, { splitId });
    return { detached: await detachSplitFilesExcept(tem, splitId, patch.fileIds), groupId, before };
  });
  await removeFilesQuietly(em, blobs, detached);
  // A one to one split tells the people it had before the edit too (one may have been taken off it).
  await events.split(em, 'edited', splitId, userId, groupId === undefined ? [...before] : []);
  return (await toSplitDtos(em, [splitId]))[0]!;
}

/** Soft delete: the row stays (GET still returns it with `deleted: true`), balances and lists drop it. Its photos are deleted. */
export async function deleteSplit(
  em: EntityManager,
  blobs: BlobStore,
  userId: string,
  splitId: string,
  now: Date,
  events: SplitEvents = noSplitEvents,
): Promise<void> {
  if (!(await canSeeSplit(em, userId, splitId))) throw new HttpError(404, 'not_found');
  const freed = await em.transactional(async (tem) => {
    // The split row first, then its group: the order an edit takes them.
    const [split] = await rows(tem, 'select group_id from splits where id = ? and deleted_at is null for update', [splitId]);
    if (split === undefined) throw new HttpError(404, 'not_found');
    await sparingThoseOut(tem, [split.group_id as string | null], () =>
      rows(tem, 'update splits set deleted_at = ?, deleted_by_id = ?, updated_at = now() where id = ?', [now.toISOString(), userId, splitId]),
    );
    return detachSplitFiles(tem, splitId);
  });
  await removeFilesQuietly(em, blobs, freed);
  await events.split(em, 'deleted', splitId, userId);
}

export interface BalanceSummary {
  owedToYouPaise: number;
  youOwePaise: number;
  lentThisMonthPaise: number;
  borrowedThisMonthPaise: number;
}

/** Totals across all groups; `month` is an IST month `YYYY-MM`. */
export async function balanceSummary(em: EntityManager, userId: string, month: string): Promise<BalanceSummary> {
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) throw new HttpError(400, 'bad_request');
  const nets = await balances(em, userId);
  const start = `${month}-01`;
  const inMonth = "s.deleted_at is null and s.occurred_on >= ?::date and s.occurred_on < (?::date + interval '1 month')";
  const sum = async (cond: string, params: unknown[]): Promise<number> =>
    Number(
      (
        await rows(
          em,
          `select coalesce(sum(ss.paise), 0) as total from split_shares ss join splits s on s.id = ss.split_id where ${inMonth} and ${cond}`,
          [start, start, ...params],
        )
      )[0]!.total,
    );
  return {
    owedToYouPaise: nets.filter((b) => b.netPaise > 0).reduce((t, b) => t + b.netPaise, 0),
    youOwePaise: nets.filter((b) => b.netPaise < 0).reduce((t, b) => t - b.netPaise, 0),
    lentThisMonthPaise: await sum('s.payer_id = ? and ss.user_id <> ?', [userId, userId]),
    borrowedThisMonthPaise: await sum('ss.user_id = ? and s.payer_id <> ?', [userId, userId]),
  };
}

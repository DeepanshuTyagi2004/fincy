import type { EntityManager } from '@mikro-orm/postgresql';
import { HttpError } from '../../http/errors.js';
import { connectedAmong, isCurrentMember, liveUserExists } from './splits.service.js';

/** A rejected invite cannot be sent again for this long. */
/** A group holds at most this many current members. */
export const MAX_GROUP_MEMBERS = 50;
export const REINVITE_COOLDOWN_MS = 24 * 60 * 60 * 1000;
const UNIQUE_VIOLATION = '23505';

export interface InvitePerson {
  userId: string;
  name: string;
  orbHue: string;
}

export interface InviteDto {
  id: string;
  groupId: string | null;
  groupName: string | null;
  groupPhotoFileId: string | null;
  inviter: InvitePerson;
  invitee: InvitePerson;
  status: 'pending' | 'accepted' | 'rejected' | 'cancelled';
  createdAt: string;
}

/**
 * Called after the database change has committed, so a hook (push, in Task 5) never announces
 * something that rolled back. A hook must not throw: the invite is already saved.
 */
export interface InviteEvents {
  onInvite(invite: InviteDto): void | Promise<void>;
  onAccepted(invite: InviteDto): void | Promise<void>;
}

export const noInviteEvents: InviteEvents = { onInvite: () => undefined, onAccepted: () => undefined };

type Row = Record<string, unknown>;
const rows = async (em: EntityManager, sql: string, params: unknown[]): Promise<Row[]> =>
  (await em.execute(sql, params as never[])) as unknown as Row[];

/** Invites as DTOs, newest first. */
export async function inviteDtos(em: EntityManager, ids: string[]): Promise<InviteDto[]> {
  if (ids.length === 0) return [];
  const found = await rows(
    em,
    `select i.id, i.group_id, i.status, i.created_at, g.name as group_name, g.photo_file_id,
            inv.id as inviter_id, inv.name as inviter_name, inv.orb_hue as inviter_hue,
            tee.id as invitee_id, tee.name as invitee_name, tee.orb_hue as invitee_hue
       from group_member_invites i
       join users inv on inv.id = i.inviter_id
       join users tee on tee.id = i.invitee_id
       left join groups g on g.id = i.group_id
      where i.id in (${ids.map(() => '?').join(', ')})
      order by i.created_at desc, i.id`,
    ids,
  );
  return found.map((r) => ({
    id: r.id as string,
    groupId: (r.group_id as string | null) ?? null,
    groupName: (r.group_name as string | null) ?? null,
    groupPhotoFileId: (r.photo_file_id as string | null) ?? null,
    inviter: { userId: r.inviter_id as string, name: r.inviter_name as string, orbHue: r.inviter_hue as string },
    invitee: { userId: r.invitee_id as string, name: r.invitee_name as string, orbHue: r.invitee_hue as string },
    status: r.status as InviteDto['status'],
    createdAt: new Date(r.created_at as string).toISOString(),
  }));
}

async function oneDto(em: EntityManager, id: string): Promise<InviteDto> {
  return (await inviteDtos(em, [id]))[0]!;
}

/** Inserts a pending invite; resolves to the existing pending one when it already exists (race-safe). */
export async function insertPending(em: EntityManager, groupId: string | null, inviterId: string, inviteeId: string): Promise<string> {
  const id = crypto.randomUUID();
  try {
    await em.execute(
      `insert into group_member_invites (id, created_at, updated_at, group_id, inviter_id, invitee_id, status)
       values (?, now(), now(), ?, ?, ?, 'pending')`,
      [id, groupId, inviterId, inviteeId] as never[],
    );
    return id;
  } catch (err) {
    if ((err as { code?: string }).code !== UNIQUE_VIOLATION) throw err;
    const [existing] = await rows(
      em,
      groupId === null
        ? `select id from group_member_invites where group_id is null and status = 'pending'
            and least(inviter_id, invitee_id) = least(?::uuid, ?::uuid) and greatest(inviter_id, invitee_id) = greatest(?::uuid, ?::uuid)`
        : `select id from group_member_invites where group_id = ? and invitee_id = ? and status = 'pending'`,
      groupId === null ? [inviterId, inviteeId, inviterId, inviteeId] : [groupId, inviteeId],
    );
    return existing!.id as string;
  }
}

/** 409 `reinvite_too_soon` when the person rejected (or the inviter cancelled) an invite like this one less than 24 h ago. */
async function requireCooledDown(em: EntityManager, groupId: string | null, inviterId: string, inviteeId: string, now: Date): Promise<void> {
  const since = new Date(now.getTime() - REINVITE_COOLDOWN_MS).toISOString();
  const recent =
    groupId === null
      ? await rows(
          em,
          `select 1 from group_member_invites where group_id is null and status in ('rejected', 'cancelled') and responded_at > ?
            and invitee_id = ? and inviter_id = ?`,
          [since, inviteeId, inviterId],
        )
      : await rows(
          em,
          `select 1 from group_member_invites where group_id = ? and status in ('rejected', 'cancelled') and responded_at > ? and invitee_id = ?`,
          [groupId, since, inviteeId],
        );
  if (recent.length > 0) throw new HttpError(409, 'reinvite_too_soon');
}

/**
 * Invites a Fincy user to a group. The caller must be a current member (404 otherwise). An invite that is
 * already pending is returned as it is. Used by `createGroup` too (`groupId` just created).
 */
export async function inviteToGroup(
  em: EntityManager,
  userId: string,
  groupId: string,
  inviteeId: string,
  now: Date,
  events: InviteEvents = noInviteEvents,
): Promise<InviteDto> {
  if (!(await isCurrentMember(em, groupId, userId))) throw new HttpError(404, 'not_found');
  if (inviteeId === userId || !(await liveUserExists(em, inviteeId))) throw new HttpError(400, 'invalid_members');
  if (await isCurrentMember(em, groupId, inviteeId)) throw new HttpError(409, 'already_member');
  const [pending] = await rows(em, `select id from group_member_invites where group_id = ? and invitee_id = ? and status = 'pending'`, [
    groupId,
    inviteeId,
  ]);
  if (pending !== undefined) return oneDto(em, pending.id as string);
  await requireCooledDown(em, groupId, userId, inviteeId, now);
  const dto = await oneDto(em, await insertPending(em, groupId, userId, inviteeId));
  await events.onInvite(dto);
  return dto;
}

/** Group invites made while creating a group: the inviter is the creator and the invitees are live users. */
export async function createGroupInvites(
  tx: EntityManager,
  groupId: string,
  inviterId: string,
  inviteeIds: string[],
): Promise<string[]> {
  const ids: string[] = [];
  for (const inviteeId of inviteeIds) {
    const id = crypto.randomUUID();
    await tx.execute(
      `insert into group_member_invites (id, created_at, updated_at, group_id, inviter_id, invitee_id, status)
       values (?, now(), now(), ?, ?, ?, 'pending')`,
      [id, groupId, inviterId, inviteeId] as never[],
    );
    ids.push(id);
  }
  return ids;
}

/**
 * Asks a Fincy user to connect one to one (so the two can split outside a group). Already connected (a
 * connection, or a shared group) gives `{connected:true}`. A request the other person sent first is accepted at once.
 */
export async function requestConnection(
  em: EntityManager,
  userId: string,
  otherId: string,
  now: Date,
  events: InviteEvents = noInviteEvents,
): Promise<InviteDto | { connected: true }> {
  if (otherId === userId || !(await liveUserExists(em, otherId))) throw new HttpError(400, 'invalid_members');
  if ((await connectedAmong(em, userId, [otherId])).size > 0) return { connected: true };
  const [pending] = await rows(
    em,
    `select id, inviter_id from group_member_invites where group_id is null and status = 'pending'
      and least(inviter_id, invitee_id) = least(?::uuid, ?::uuid) and greatest(inviter_id, invitee_id) = greatest(?::uuid, ?::uuid)`,
    [userId, otherId, userId, otherId],
  );
  if (pending !== undefined && pending.inviter_id === userId) return oneDto(em, pending.id as string);
  if (pending !== undefined) {
    await acceptInvite(em, userId, pending.id as string, now, events);
    return { connected: true };
  }
  await requireCooledDown(em, null, userId, otherId, now);
  const dto = await oneDto(em, await insertPending(em, null, userId, otherId));
  await events.onInvite(dto);
  return dto;
}

/** Pending invites to the caller (`incoming`) and from the caller (`outgoing`), newest first. A deleted group's invites are hidden. */
export async function listInvites(em: EntityManager, userId: string): Promise<{ incoming: InviteDto[]; outgoing: InviteDto[] }> {
  const pending = (column: 'invitee_id' | 'inviter_id') =>
    rows(
      em,
      `select i.id from group_member_invites i left join groups g on g.id = i.group_id
        where i.${column} = ? and i.status = 'pending' and (i.group_id is null or g.deleted_at is null)`,
      [userId],
    );
  const ids = async (column: 'invitee_id' | 'inviter_id') => (await pending(column)).map((r) => r.id as string);
  return { incoming: await inviteDtos(em, await ids('invitee_id')), outgoing: await inviteDtos(em, await ids('inviter_id')) };
}

/** Accepts an invite addressed to the caller. Any other person, or a settled invite, gets 404. */
export async function acceptInvite(
  em: EntityManager,
  userId: string,
  inviteId: string,
  now: Date,
  events: InviteEvents = noInviteEvents,
): Promise<InviteDto> {
  await em.transactional(async (tx) => {
    const [invite] = await rows(
      tx,
      `select id, group_id, inviter_id from group_member_invites where id = ? and invitee_id = ? and status = 'pending' for update`,
      [inviteId, userId],
    );
    if (invite === undefined) throw new HttpError(404, 'not_found');
    const groupId = invite.group_id as string | null;
    if (groupId === null) {
      const [a, b] = [userId, invite.inviter_id as string].sort() as [string, string];
      await tx.execute(
        `insert into connections (id, created_at, updated_at, user_a_id, user_b_id) values (?, now(), now(), ?, ?)
         on conflict (user_a_id, user_b_id) do nothing`,
        [crypto.randomUUID(), a, b] as never[],
      );
    } else {
      // The group row is locked so the 50-member cap cannot be raced past; a deleted group cannot be joined.
      const locked = await rows(tx, 'select 1 from groups where id = ? and deleted_at is null for update', [groupId]);
      if (locked.length === 0) throw new HttpError(404, 'not_found');
      if (!(await isCurrentMember(tx, groupId, userId))) {
        const [{ n }] = (await rows(tx, 'select count(*) as n from group_members where group_id = ? and left_at is null', [groupId])) as [
          { n: string },
        ];
        if (Number(n) >= MAX_GROUP_MEMBERS) throw new HttpError(409, 'group_full');
        // A member who left keeps their row (unique per group and user): coming back clears `left_at`.
        await tx.execute(
          `insert into group_members (id, created_at, updated_at, group_id, user_id) values (?, now(), now(), ?, ?)
           on conflict (group_id, user_id) do update set left_at = null, updated_at = now()`,
          [crypto.randomUUID(), groupId, userId] as never[],
        );
      }
    }
    await tx.execute(`update group_member_invites set status = 'accepted', responded_at = ?, updated_at = now() where id = ?`, [
      now.toISOString(),
      inviteId,
    ] as never[]);
  });
  const dto = await oneDto(em, inviteId);
  await events.onAccepted(dto);
  return dto;
}

/** Rejects an invite addressed to the caller. The inviter cannot send it again for 24 h. */
export async function rejectInvite(em: EntityManager, userId: string, inviteId: string, now: Date): Promise<InviteDto> {
  const done = await rows(
    em,
    `update group_member_invites set status = 'rejected', responded_at = ?, updated_at = now()
      where id = ? and invitee_id = ? and status = 'pending' returning id`,
    [now.toISOString(), inviteId, userId],
  );
  if (done.length === 0) throw new HttpError(404, 'not_found');
  return oneDto(em, inviteId);
}

/** Withdraws a pending invite: the person who sent it (who then waits 24 h to send it again), or any current member of its group. Anyone else gets 404. */
export async function cancelInvite(em: EntityManager, userId: string, inviteId: string, now: Date): Promise<void> {
  const [invite] = await rows(em, `select group_id, inviter_id from group_member_invites where id = ? and status = 'pending'`, [inviteId]);
  const groupId = (invite?.group_id as string | null | undefined) ?? null;
  const allowed = invite !== undefined && (invite.inviter_id === userId || (groupId !== null && (await isCurrentMember(em, groupId, userId))));
  if (!allowed) throw new HttpError(404, 'not_found');
  // The inviter cancelling starts the same 24 h cooldown as a rejection (no invite/cancel push spam); another member's cancel does not.
  await em.execute(
    `update group_member_invites set status = 'cancelled', responded_at = case when inviter_id = ? then ?::timestamptz else responded_at end,
            updated_at = now() where id = ? and status = 'pending'`,
    [userId, now.toISOString(), inviteId] as never[],
  );
}

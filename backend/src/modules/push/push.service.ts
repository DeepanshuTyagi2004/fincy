import type { EntityManager } from '@mikro-orm/postgresql';
import { HttpError } from '../../http/errors.js';
import type { InviteEvents } from '../splits/member-invites.service.js';

/**
 * Push notifications. Requests only enqueue a `push.send` job (after their transaction committed); the job
 * loads the device tokens and talks to FCM, so a request never waits on FCM and a push failure never fails it.
 * Tokens are device identifiers: they are never logged and never leave this module except to FCM.
 * No runtime import from the splits module (type imports only), so the modules never import each other in a loop.
 */

export interface PushMessage {
  title: string;
  body: string;
  /** FCM data values must be strings. */
  data: Record<string, string>;
}

export interface PushPort {
  /** `invalidTokens` are tokens FCM says are dead; the caller deletes them. A thrown error means "retry the job". */
  send(tokens: string[], msg: PushMessage): Promise<{ invalidTokens: string[] }>;
}

export interface PushJob {
  userIds: string[];
  msg: PushMessage;
}

/** Puts a job on the queue (pg-boss in production, an inline runner in tests). */
export type PushEnqueue = (job: PushJob) => Promise<void>;

type Row = Record<string, unknown>;
const rows = async (em: EntityManager, sql: string, params: unknown[]): Promise<Row[]> =>
  (await em.execute(sql, params as never[])) as unknown as Row[];
const marks = (n: number) => Array.from({ length: n }, () => '?').join(', ');

/** Paise as rupees with Indian grouping and no paise when whole: 125000 -> "₹1,250", 125050 -> "₹1,250.50", 12500000 -> "₹1,25,000". */
export function formatRupees(paise: number): string {
  const whole = String(Math.floor(paise / 100));
  const cents = paise % 100;
  const head = whole.slice(0, -3);
  const grouped = head === '' ? whole : `${head.replace(/\B(?=(\d{2})+$)/g, ',')},${whole.slice(-3)}`;
  return `₹${grouped}${cents === 0 ? '' : `.${String(cents).padStart(2, '0')}`}`;
}

/**
 * Enqueues `msg` for `userIds`, leaving out the actor and anybody who turned split notifications off (or
 * whose account is deleted). Never throws: a failure is logged as a code word only.
 */
export async function notifyUsers(
  em: EntityManager,
  enqueue: PushEnqueue,
  userIds: string[],
  msg: PushMessage,
  actorId?: string,
): Promise<void> {
  try {
    const wanted = [...new Set(userIds)].filter((id) => id !== actorId);
    if (wanted.length === 0) return;
    const allowed = await rows(
      em,
      `select id from users where id in (${marks(wanted.length)}) and split_push and deleted_at is null`,
      wanted,
    );
    if (allowed.length === 0) return;
    await enqueue({ userIds: allowed.map((r) => r.id as string), msg });
  } catch {
    console.error('push_enqueue_failed');
  }
}

/** The `push.send` job: sends to every token of the users, then forgets the tokens FCM reported dead. */
export async function runPushJob(em: EntityManager, port: PushPort, job: PushJob): Promise<void> {
  const tokens = (await rows(em, `select token from push_tokens where user_id in (${marks(job.userIds.length)})`, job.userIds)).map(
    (r) => r.token as string,
  );
  if (tokens.length === 0) return;
  const { invalidTokens } = await port.send(tokens, job.msg);
  if (invalidTokens.length > 0) await rows(em, `delete from push_tokens where token in (${marks(invalidTokens.length)})`, invalidTokens);
}

/**
 * Stores the token for this device (one row per user and device). A token seen on another account moves here.
 * Only a signed-in device may register (403 `device_signed_out`): an access token outlives "sign out
 * everywhere" by up to 15 minutes. The share lock on the device row orders this with that sign-out.
 * The user row is locked first, as the insert's foreign key would lock it after the device: `refresh` and
 * account deletion lock the user and then the device, so the two orders deadlock.
 */
async function storePushToken(
  em: EntityManager,
  userId: string,
  deviceId: string,
  token: string,
  platform: 'android' | 'ios',
): Promise<void> {
  await em.transactional(async (tx) => {
    await tx.execute('select 1 from users where id = ? for key share', [userId] as never[]);
    const live = await rows(tx, 'select 1 from devices where user_id = ? and device_id = ? and revoked_at is null for share', [userId, deviceId]);
    if (live.length === 0) throw new HttpError(403, 'device_signed_out');
    await tx.execute('delete from push_tokens where token = ? and not (user_id = ? and device_id = ?)', [token, userId, deviceId] as never[]);
    await tx.execute(
      `insert into push_tokens (id, created_at, updated_at, user_id, device_id, token, platform)
       values (?, now(), now(), ?, ?, ?, ?)
       on conflict (user_id, device_id) do update set token = excluded.token, platform = excluded.platform, updated_at = now()`,
      [crypto.randomUUID(), userId, deviceId, token, platform] as never[],
    );
  });
}

/** Two requests moving the same token at once can both pass the delete and collide on the unique token: the loser retries once. */
export async function upsertPushToken(
  em: EntityManager,
  userId: string,
  deviceId: string,
  token: string,
  platform: 'android' | 'ios',
): Promise<void> {
  try {
    await storePushToken(em, userId, deviceId, token, platform);
  } catch (err) {
    if ((err as { code?: string }).code !== '23505') throw err;
    await storePushToken(em, userId, deviceId, token, platform);
  }
}

export async function deletePushToken(em: EntityManager, userId: string, deviceId: string): Promise<void> {
  await em.execute('delete from push_tokens where user_id = ? and device_id = ?', [userId, deviceId] as never[]);
}

export type SplitEventKind = 'added' | 'edited' | 'deleted';

/** Called after the database change has committed. Implementations never throw. */
export interface SplitEvents {
  split(em: EntityManager, kind: SplitEventKind, splitId: string, actorId: string, alsoNotify?: string[]): Promise<void>;
  settlement(em: EntityManager, actorId: string, withUserId: string, paise: number, groupId?: string): Promise<void>;
  /** A settle-up was removed: tells the other person in it. */
  settlementDeleted(em: EntityManager, actorId: string, counterpartId: string, settlementId: string, paise: number, groupId?: string): Promise<void>;
}

export const noSplitEvents: SplitEvents = {
  split: async () => undefined,
  settlement: async () => undefined,
  settlementDeleted: async () => undefined,
};

const nameOf = async (em: EntityManager, id: string): Promise<string> =>
  ((await rows(em, 'select name from users where id = ?', [id]))[0]!.name as string) || 'Someone';

/** Push-backed split and settlement events. */
export function createSplitEvents(enqueue: PushEnqueue): SplitEvents {
  const safely = async (what: () => Promise<void>) => {
    try {
      await what();
    } catch {
      console.error('push_event_failed');
    }
  };
  return {
    split: (em, kind, splitId, actorId, alsoNotify = []) =>
      safely(async () => {
        const [split] = await rows(
          em,
          `select s.group_id, s.paise, s.payer_id, g.name as group_name from splits s left join groups g on g.id = s.group_id where s.id = ?`,
          [splitId],
        );
        const groupId = (split!.group_id as string | null) ?? null;
        const people = new Set<string>(alsoNotify);
        if (groupId === null) {
          people.add(split!.payer_id as string);
          for (const r of await rows(em, 'select user_id from split_shares where split_id = ?', [splitId])) people.add(r.user_id as string);
        } else {
          // Only current members can still see the group; someone who left is not told.
          const members = await rows(
            em,
            `select m.user_id from group_members m join groups g on g.id = m.group_id
              where m.group_id = ? and m.left_at is null and g.deleted_at is null`,
            [groupId],
          );
          for (const m of members) people.add(m.user_id as string);
        }
        const actor = await nameOf(em, actorId);
        const where = groupId === null ? 'with you' : `in ${split!.group_name as string}`;
        const body =
          kind === 'added'
            ? `${actor} added a ${formatRupees(split!.paise as number)} split ${where}`
            : `${actor} ${kind} a split ${where}`;
        const data: Record<string, string> = { kind: `split_${kind}`, splitId };
        if (groupId !== null) data.groupId = groupId;
        await notifyUsers(em, enqueue, [...people], { title: 'Fincy', body, data }, actorId);
      }),
    settlement: (em, actorId, withUserId, paise, groupId) =>
      safely(async () => {
        // No money moved: debts in different groups cancelled each other out.
        const what = paise === 0 ? 'settled up your balances with you' : `recorded a ${formatRupees(paise)} settle-up with you`;
        const body = `${await nameOf(em, actorId)} ${what}`;
        const data: Record<string, string> = { kind: 'settlement' };
        if (groupId !== undefined) data.groupId = groupId;
        await notifyUsers(em, enqueue, [withUserId], { title: 'Fincy', body, data }, actorId);
      }),
    settlementDeleted: (em, actorId, counterpartId, settlementId, paise, groupId) =>
      safely(async () => {
        const what = paise === 0 ? 'removed a settle-up with you' : `removed a ${formatRupees(paise)} settle-up`;
        const body = `${await nameOf(em, actorId)} ${what}`;
        const data: Record<string, string> = { kind: 'settlement', settlementId };
        if (groupId !== undefined) data.groupId = groupId;
        await notifyUsers(em, enqueue, [counterpartId], { title: 'Fincy', body, data }, actorId);
      }),
  };
}

/** Push-backed invite hooks. `emFactory` gives a fresh entity manager, since the hooks run after the request's work. */
export function createInviteEvents(emFactory: () => EntityManager, enqueue: PushEnqueue): InviteEvents {
  const send = async (invite: Parameters<InviteEvents['onInvite']>[0], accepted: boolean) => {
    try {
      const em = emFactory();
      const inviterName = invite.inviter.name || 'Someone';
      const inviteeName = invite.invitee.name || 'Someone';
      const body = accepted
        ? invite.groupName === null
          ? `${inviteeName} accepted your split request`
          : `${inviteeName} joined ${invite.groupName}`
        : invite.groupName === null
          ? `${inviterName} wants to split with you`
          : `${inviterName} invited you to ${invite.groupName}`;
      const data: Record<string, string> = { kind: accepted ? 'invite_accepted' : 'invite', inviteId: invite.id };
      if (invite.groupId !== null) data.groupId = invite.groupId;
      await notifyUsers(em, enqueue, [accepted ? invite.inviter.userId : invite.invitee.userId], { title: 'Fincy', body, data });
    } catch {
      console.error('push_event_failed');
    }
  };
  return { onInvite: (invite) => send(invite, false), onAccepted: (invite) => send(invite, true) };
}

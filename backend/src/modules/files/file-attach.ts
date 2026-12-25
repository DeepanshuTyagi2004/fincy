import type { EntityManager } from '@mikro-orm/postgresql';
import { HttpError } from '../../http/errors.js';
import type { BlobStore } from './blob-store.js';

/**
 * Attaching and removing files. No dependency on the splits service (which uses this),
 * so the two modules never import each other in a loop.
 */

type Row = Record<string, unknown>;
const rows = async (em: EntityManager, sql: string, params: unknown[]): Promise<Row[]> =>
  (await em.execute(sql, params as never[])) as unknown as Row[];
const marks = (n: number) => Array.from({ length: n }, () => '?').join(', ');

export type AttachTarget = { splitId: string } | { groupId: string };

/**
 * Attaches uploaded files to a split or group. Each file must be the caller's own upload of the
 * right kind and not attached anywhere yet; a file already attached to this same target is kept
 * as is (an edit re-sends the ids it keeps). Anything else is 400 `invalid_file`. A split's photos
 * keep the order of `fileIds`.
 */
export async function attachFiles(em: EntityManager, userId: string, fileIds: string[], target: AttachTarget): Promise<void> {
  if (fileIds.length === 0) return;
  if (new Set(fileIds).size !== fileIds.length) throw new HttpError(400, 'invalid_file');
  const [kind, column, targetId] = 'splitId' in target ? (['split_photo', 'split_id', target.splitId] as const) : (['group_photo', 'group_id', target.groupId] as const);
  const found = await rows(em, `select id, owner_id, kind, group_id, split_id from files where id in (${marks(fileIds.length)}) for update`, fileIds);
  if (found.length !== fileIds.length) throw new HttpError(400, 'invalid_file');
  const toAttach: string[] = [];
  for (const f of found) {
    const attachedHere = f[column] === targetId;
    const free = f.group_id === null && f.split_id === null;
    if (attachedHere) continue;
    if (!free || f.owner_id !== userId || f.kind !== kind) throw new HttpError(400, 'invalid_file');
    toAttach.push(f.id as string);
  }
  if (toAttach.length > 0) {
    await rows(em, `update files set ${column} = ?, updated_at = now() where id in (${marks(toAttach.length)})`, [targetId, ...toAttach]);
  }
  if (kind === 'split_photo') {
    for (const [position, id] of fileIds.entries()) await rows(em, 'update files set position = ? where id = ?', [position, id]);
  }
}

/** Detaches (keeps the row and blob) the files of `split` that are not in `keep`; returns their ids for `removeFiles` after commit. */
export async function detachSplitFilesExcept(em: EntityManager, splitId: string, keep: string[]): Promise<string[]> {
  const current = await rows(em, 'select id from files where split_id = ?', [splitId]);
  const drop = current.map((r) => r.id as string).filter((id) => !keep.includes(id));
  if (drop.length > 0) await rows(em, `update files set split_id = null, updated_at = now() where id in (${marks(drop.length)})`, drop);
  return drop;
}

/** Deletes the blobs, then the rows. A failed blob delete leaves the row, so a retry or the purge job finds it. */
export async function removeFiles(em: EntityManager, blobs: BlobStore, fileIds: string[]): Promise<void> {
  if (fileIds.length === 0) return;
  const found = await rows(em, `select id, storage_key from files where id in (${marks(fileIds.length)})`, fileIds);
  for (const f of found) await blobs.delete(f.storage_key as string);
  await rows(em, `delete from files where id in (${marks(fileIds.length)})`, fileIds);
}

const idsOf = async (em: EntityManager, sql: string, params: unknown[]) => (await rows(em, sql, params)).map((r) => r.id as string);

/** Frees every file of a split (inside the delete transaction); returns their ids for `removeFilesQuietly` after commit. */
export async function detachSplitFiles(em: EntityManager, splitId: string): Promise<string[]> {
  return idsOf(em, 'update files set split_id = null, updated_at = now() where split_id = ? returning id', [splitId]);
}

/** Frees a group's photo and its splits' files, and clears the photo id (inside the delete transaction). */
export async function detachGroupFiles(em: EntityManager, groupId: string): Promise<string[]> {
  await rows(em, 'update groups set photo_file_id = null where id = ?', [groupId]);
  return idsOf(
    em,
    `update files set group_id = null, split_id = null, updated_at = now()
      where group_id = ? or split_id in (select id from splits where group_id = ?) returning id`,
    [groupId, groupId],
  );
}

/**
 * Removes files already detached from their split or group, after the delete committed. A storage failure
 * is logged (a count, no ids) and never changes the response: the rows stay unattached, so the purge job retries.
 */
export async function removeFilesQuietly(em: EntityManager, blobs: BlobStore, fileIds: string[]): Promise<void> {
  try {
    await removeFiles(em, blobs, fileIds);
  } catch {
    console.error('files_remove_failed', { count: fileIds.length });
  }
}

/**
 * Account deletion, inside the delete transaction: every file the user uploaded leaves its split or group, so
 * nobody else can read it from that moment and the purge job can finish a removal that fails or never runs.
 */
export async function detachOwnedFiles(em: EntityManager, userId: string): Promise<void> {
  await rows(em, 'update groups set photo_file_id = null where photo_file_id in (select id from files where owner_id = ?)', [userId]);
  await rows(em, 'update files set group_id = null, split_id = null, updated_at = now() where owner_id = ?', [userId]);
}

/** Account deletion, after the commit: removes the user's files. */
export async function removeOwnedFiles(em: EntityManager, blobs: BlobStore, userId: string): Promise<void> {
  await removeFiles(em, blobs, await idsOf(em, 'select id from files where owner_id = ?', [userId]));
}

export const PURGE_AFTER_HOURS = 24;
const PURGE_BATCH = 1000;

/**
 * Files nobody attached within 24 h (abandoned uploads, detached or orphaned by a deleted group or split),
 * and unattached files of deleted accounts. Returns how many were removed.
 */
export async function purgeUnattachedFiles(em: EntityManager, blobs: BlobStore, now: Date): Promise<number> {
  const cutoff = new Date(now.getTime() - PURGE_AFTER_HOURS * 60 * 60 * 1000).toISOString();
  // Row locks (skip locked) so a file being attached right now is left alone; attach waits for the lock and then finds it gone.
  return em.transactional(async (tem) => {
    const ids = await idsOf(
      tem,
      `select f.id from files f join users u on u.id = f.owner_id
        where f.group_id is null and f.split_id is null and (f.created_at < ? or u.deleted_at is not null)
        limit ${PURGE_BATCH} for update of f skip locked`,
      [cutoff],
    );
    await removeFiles(tem, blobs, ids);
    return ids.length;
  });
}

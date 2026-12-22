import type { EntityManager } from '@mikro-orm/postgresql';
import { HttpError } from '../../http/errors.js';
import { canSeeSplit, isCurrentMember } from '../splits/splits.service.js';
import type { BlobStore } from './blob-store.js';
import { FILE_KINDS, type FileKind } from './files.entity.js';
import { stripImageMetadata } from './image-metadata.js';

export { attachFiles } from './file-attach.js';

export interface FileRow {
  id: string;
  ownerId: string;
  kind: FileKind;
  storageKey: string;
  contentType: string;
  bytes: number;
  groupId: string | null;
  splitId: string | null;
}

export const IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;
export type ImageType = (typeof IMAGE_TYPES)[number];

const startsWith = (b: Buffer, sig: number[], at = 0) => sig.every((v, i) => b[at + i] === v);

/** The real type of an image from its first bytes, or `null` when it is not JPEG, PNG or WebP. */
export function detectImageType(bytes: Buffer): ImageType | null {
  if (startsWith(bytes, [0xff, 0xd8, 0xff])) return 'image/jpeg';
  if (startsWith(bytes, [0x89, 0x50, 0x4e, 0x47])) return 'image/png';
  if (startsWith(bytes, [0x52, 0x49, 0x46, 0x46]) && startsWith(bytes, [0x57, 0x45, 0x42, 0x50], 8)) return 'image/webp';
  return null;
}

export function parseFileKind(raw: unknown): FileKind {
  const kind = FILE_KINDS.find((k) => k === raw);
  if (kind === undefined) throw new HttpError(400, 'invalid_file');
  return kind;
}

/**
 * Stores an upload for `userId`. The bytes must really be the image type the caller declared
 * (400 `invalid_file` otherwise). Camera metadata such as GPS is removed before it is stored.
 * The file stays unattached until a split or group claims it.
 */
export async function createFile(
  em: EntityManager,
  blobs: BlobStore,
  userId: string,
  kind: FileKind,
  declaredType: string,
  uploaded: Buffer,
): Promise<{ id: string }> {
  const type = detectImageType(uploaded);
  if (type === null || type !== declaredType) throw new HttpError(400, 'invalid_file');
  const bytes = stripImageMetadata(uploaded, type);
  const id = crypto.randomUUID();
  const storageKey = `files/${id}`;
  await blobs.put(storageKey, bytes, declaredType);
  try {
    await em.execute(
      `insert into files (id, created_at, updated_at, owner_id, kind, storage_key, content_type, bytes)
       values (?, now(), now(), ?, ?, ?, ?, ?)`,
      [id, userId, kind, storageKey, declaredType, bytes.length] as never[],
    );
  } catch (err) {
    await blobs.delete(storageKey);
    throw err;
  }
  return { id };
}

/** True while the person has a pending invite to the (live) group: they may see its photo before they accept. */
async function hasPendingInvite(em: EntityManager, userId: string, groupId: string): Promise<boolean> {
  const found = await em.execute(
    `select 1 from group_member_invites i join groups g on g.id = i.group_id
      where i.group_id = ? and i.invitee_id = ? and i.status = 'pending' and g.deleted_at is null`,
    [groupId, userId] as never[],
  );
  return found.length > 0;
}

/**
 * The file when `userId` may read it, otherwise `null` (the route answers 404 for both "missing" and "not yours").
 * Allowed: the uploader; a current member of the group, or someone with a pending invite to it (group photo); a participant or current group member (split photo).
 * A member who left, or a deleted group, loses access at once.
 */
export async function canReadFile(em: EntityManager, userId: string, fileId: string): Promise<FileRow | null> {
  const [r] = (await em.execute(
    'select id, owner_id, kind, storage_key, content_type, bytes, group_id, split_id from files where id = ?',
    [fileId] as never[],
  )) as unknown as Record<string, unknown>[];
  if (r === undefined) return null;
  const file: FileRow = {
    id: r.id as string,
    ownerId: r.owner_id as string,
    kind: r.kind as FileKind,
    storageKey: r.storage_key as string,
    contentType: r.content_type as string,
    bytes: r.bytes as number,
    groupId: (r.group_id as string | null) ?? null,
    splitId: (r.split_id as string | null) ?? null,
  };
  if (file.ownerId === userId) return file;
  if (file.groupId !== null && (await isCurrentMember(em, file.groupId, userId))) return file;
  if (file.splitId !== null && (await canSeeSplit(em, userId, file.splitId))) return file;
  if (file.groupId !== null && (await hasPendingInvite(em, userId, file.groupId))) return file;
  return null;
}

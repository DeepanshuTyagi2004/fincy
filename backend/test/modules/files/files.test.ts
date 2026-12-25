import { existsSync } from 'node:fs';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { PgBoss } from 'pg-boss';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { startJobs } from '../../../src/jobs/boss.js';
import { DiskBlobStore } from '../../../src/modules/files/blob-store.js';
import { purgeUnattachedFiles } from '../../../src/modules/files/file-attach.js';
import { createFile } from '../../../src/modules/files/files.service.js';
import { FILE_PURGE_CRON, FILE_PURGE_QUEUE, registerFileJobs } from '../../../src/modules/files/jobs.js';
import { noPremium, type EntitlementPort } from '../../../src/modules/ports.js';
import { GroupMemberSchema, GroupSchema } from '../../../src/modules/splits/splits.entity.js';
import { testApp, type TestApp } from '../../support/app.js';
import { createUser } from '../../support/users.js';
import { fakeDeps, fbToken } from '../auth/fakes.js';

const premium: EntitlementPort = { ...noPremium, isPremium: async () => true };
const JPEG = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]);
const PNG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const WEBP = Buffer.from('RIFF\u0004\u0000\u0000\u0000WEBPVP8 ', 'latin1');

let dir: string;
let blobs: DiskBlobStore;
let t: TestApp;
beforeAll(async () => {
  dir = await mkdtemp(join(tmpdir(), 'fincy-blobs-'));
  blobs = new DiskBlobStore(dir);
  t = await testApp({ files: { blobs }, splits: { entitlements: premium }, auth: fakeDeps() });
});
afterAll(async () => {
  await t.close();
  await rm(dir, { recursive: true, force: true });
});

const em = () => t.db.orm.em.fork();
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sql = async (query: string, params: unknown[] = []): Promise<any[]> => em().execute(query, params);
async function user() {
  const u = await createUser(em());
  tokens.set(u.id, await t.bearer(u.id));
  return u;
}
const exists = (id: string) => existsSync(join(dir, 'files', id));

/** Cached bearer tokens by user id, so `api()` can stay synchronous (supertest requests run when awaited). */
const tokens = new Map<string, string>();
function api(method: 'get' | 'post' | 'patch' | 'delete', path: string, userId: string) {
  return request(t.app)[method](path).set('Authorization', tokens.get(userId)!);
}
async function upload(userId: string, kind = 'split_photo', bytes: Buffer = JPEG, type = 'image/jpeg') {
  const res = (api('post', '/v1/files', userId)).set('Content-Type', type).set('X-File-Kind', kind).send(bytes);
  return res;
}
async function up(userId: string, kind = 'split_photo', bytes: Buffer = JPEG, type = 'image/jpeg'): Promise<string> {
  const res = await upload(userId, kind, bytes, type);
  expect(res.status).toBe(201);
  return res.body.id as string;
}
async function group(...users: { id: string }[]) {
  const e = em();
  const g = e.create(GroupSchema, { name: 'G', createdBy: users[0]!.id } as never);
  for (const u of users) e.create(GroupMemberSchema, { group: g.id, user: u.id } as never);
  await e.flush();
  return g.id;
}
const splitBody = (payer: string, other: string, extra: Record<string, unknown> = {}) => ({
  paise: 10000,
  payerUserId: payer,
  shares: [
    { userId: payer, paise: 5000 },
    { userId: other, paise: 5000 },
  ],
  ...extra,
});
const get = (userId: string, id: string) => api('get', `/v1/files/${id}`, userId);

describe('upload and read', () => {
  it('stores a camera photo without its location (#55)', async () => {
    const a = await user();
    const app1 = Buffer.from('Exif\0\0GPS 12.97,77.59', 'latin1');
    const photo = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe1, 0, app1.length + 2]), app1, Buffer.from([0xff, 0xd9])]);
    const id = await up(a.id, 'split_photo', photo);
    const stored = (await blobs.get(`files/${id}`))!;
    expect(stored).toEqual(Buffer.from([0xff, 0xd8, 0xff, 0xd9]));
    expect((await sql('select bytes from files where id = ?', [id]))[0].bytes).toBe(4);
  });

  it('upload jpeg returns id and owner can read same bytes', async () => {
    const a = await user();
    const id = await up(a.id);
    const res = await get(a.id, id).buffer(true).parse((r, cb) => {
      const chunks: Buffer[] = [];
      r.on('data', (c: Buffer) => chunks.push(c));
      r.on('end', () => cb(null, Buffer.concat(chunks)));
    });
    expect(res.status).toBe(200);
    expect(Buffer.compare(res.body as Buffer, JPEG)).toBe(0);
    expect(res.headers['content-type']).toBe('image/jpeg');
    expect(res.headers['cache-control']).toBe('private, max-age=31536000, immutable');
    expect(res.headers['x-content-type-options']).toBe('nosniff');
    expect(exists(id)).toBe(true);
  });

  it('png and webp accepted; text with image/jpeg header rejected invalid_file', async () => {
    const a = await user();
    await up(a.id, 'split_photo', PNG, 'image/png');
    await up(a.id, 'group_photo', WEBP, 'image/webp');
    const bad = await upload(a.id, 'split_photo', Buffer.from('hello, not an image'), 'image/jpeg');
    expect(bad.status).toBe(400);
    expect(bad.body.error).toBe('invalid_file');
    // Real PNG bytes under a JPEG header do not match either.
    expect((await upload(a.id, 'split_photo', PNG, 'image/jpeg')).body.error).toBe('invalid_file');
    // RIFF that is not WebP.
    expect((await upload(a.id, 'split_photo', Buffer.from('RIFF\u0004\u0000\u0000\u0000WAVEfmt '), 'image/webp')).body.error).toBe('invalid_file');
  });

  it('rejects a missing or unknown kind, a non-image content type and an empty body', async () => {
    const a = await user();
    const noKind = (api('post', '/v1/files', a.id)).set('Content-Type', 'image/jpeg').send(JPEG);
    expect((await noKind).body.error).toBe('invalid_file');
    expect((await upload(a.id, 'avatar')).body.error).toBe('invalid_file');
    const text = (api('post', '/v1/files', a.id)).set('Content-Type', 'text/plain').set('X-File-Kind', 'split_photo').send('hello');
    expect((await text).status).toBe(400);
    expect((await upload(a.id, 'split_photo', Buffer.alloc(0))).body.error).toBe('invalid_file');
  });

  it('requires sign-in', async () => {
    expect((await request(t.app).post('/v1/files').set('Content-Type', 'image/jpeg').send(JPEG)).status).toBe(401);
    expect((await request(t.app).get('/v1/files/' + crypto.randomUUID())).status).toBe(401);
  });

  it('5 MB + 1 byte gives 413', async () => {
    const a = await user();
    const big = Buffer.concat([JPEG, Buffer.alloc(5 * 1024 * 1024 + 1 - JPEG.length)]);
    const res = await upload(a.id, 'split_photo', big);
    expect(res.status).toBe(413);
    expect(res.body.error).toBe('payload_too_large');
    const ok = Buffer.concat([JPEG, Buffer.alloc(5 * 1024 * 1024 - JPEG.length)]);
    expect((await upload(a.id, 'split_photo', ok)).status).toBe(201);
  });

  it('limits uploads to 30 a minute per user', async () => {
    const a = await user();
    for (let i = 0; i < 30; i++) expect((await upload(a.id)).status).toBe(201);
    expect((await upload(a.id)).status).toBe(429);
    expect((await upload((await user()).id)).status).toBe(201);
  });

  it('answers 404 for a bad id, an unknown file and a row whose blob is gone', async () => {
    const a = await user();
    expect((await get(a.id, 'nope')).status).toBe(404);
    expect((await get(a.id, crypto.randomUUID())).status).toBe(404);
    const id = await up(a.id);
    await blobs.delete(`files/${id}`);
    expect((await get(a.id, id)).status).toBe(404);
  });

  it('removes the blob when the row cannot be stored', async () => {
    const del = vi.spyOn(blobs, 'delete');
    await expect(createFile(em(), blobs, crypto.randomUUID(), 'split_photo', 'image/jpeg', JPEG)).rejects.toThrow();
    expect(del).toHaveBeenCalledTimes(1);
    expect(exists(String(del.mock.calls[0]![0]).slice('files/'.length))).toBe(false);
    del.mockRestore();
  });
});

describe('who can read', () => {
  it('group member reads group photo; outsider 404', async () => {
    const [a, b, out] = [await user(), await user(), await user()];
    const gid = await group(a, b);
    const id = await up(a.id, 'group_photo');
    expect((await (api('patch', `/v1/groups/${gid}`, a.id)).send({ photoFileId: id })).status).toBe(200);
    expect((await get(b.id, id)).status).toBe(200);
    expect((await get(out.id, id)).status).toBe(404);
  });

  it('split participant and group member read split photo; outsider 404', async () => {
    const [a, b, c, out] = [await user(), await user(), await user(), await user()];
    const gid = await group(a, b, c);
    const gFile = await up(a.id);
    // In a group any member may read, even one in neither payer nor shares.
    const inGroup = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [gFile] }));
    expect(inGroup.status).toBe(201);
    expect(inGroup.body.fileIds).toEqual([gFile]);
    expect((await get(c.id, gFile)).status).toBe(200);
    expect((await get(out.id, gFile)).status).toBe(404);

    // Outside a group: the people in the split only.
    await group(a, b);
    const dFile = await up(a.id);
    const direct = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { fileIds: [dFile] }));
    expect(direct.status).toBe(201);
    expect((await get(b.id, dFile)).status).toBe(200);
    expect((await get(c.id, dFile)).status).toBe(404);
    expect((await (api('get', `/v1/splits/${direct.body.id}`, b.id)).send()).body.fileIds).toEqual([dFile]);
  });

  it('left member cannot read group split photo', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const id = await up(a.id);
    expect((await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [id] }))).status).toBe(201);
    expect((await get(b.id, id)).status).toBe(200);
    await sql('update group_members set left_at = now() where group_id = ? and user_id = ?', [gid, b.id]);
    expect((await get(b.id, id)).status).toBe(404);
    // The uploader keeps access to their own upload.
    expect((await get(a.id, id)).status).toBe(200);
  });
});

describe('attaching', () => {
  it("attaching someone else's file gives invalid_file", async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const id = await up(b.id);
    const res = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [id] }));
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('invalid_file');
    expect(await sql('select 1 from files where id = ? and split_id is null', [id])).toHaveLength(1);
  });

  it('attaching an already attached file, a wrong kind, an unknown id or a repeated id gives invalid_file', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const id = await up(a.id);
    const first = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [id] }));
    expect(first.status).toBe(201);
    const send = async (fileIds: string[]) => (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds }));
    expect((await send([id])).body.error).toBe('invalid_file');
    expect((await send([await up(a.id, 'group_photo')])).body.error).toBe('invalid_file');
    expect((await send([crypto.randomUUID()])).body.error).toBe('invalid_file');
    const fresh = await up(a.id);
    expect((await send([fresh, fresh])).body.error).toBe('invalid_file');
    // A failed create leaves the file free to use.
    expect((await send([fresh])).status).toBe(201);
  });

  it('more than 4 fileIds gives 400', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const ids = await Promise.all([1, 2, 3, 4, 5].map(() => up(a.id)));
    const res = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: ids }));
    expect(res.status).toBe(400);
    const four = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: ids.slice(0, 4) }));
    expect(four.status).toBe(201);
    expect([...four.body.fileIds].sort()).toEqual(ids.slice(0, 4).sort());
  });

  it('photos keep the order sent, on create and after an edit', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    // Uploaded in one order, sent in the other.
    const [f1, f2, f3] = [await up(a.id), await up(a.id), await up(a.id)];
    const made = await api('post', '/v1/splits', a.id).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [f2, f1] }));
    expect(made.body.fileIds).toEqual([f2, f1]);
    const sid = made.body.id as string;
    expect((await api('patch', `/v1/splits/${sid}`, a.id).send({ fileIds: [f3, f1, f2] })).body.fileIds).toEqual([f3, f1, f2]);
    expect((await api('get', `/v1/splits/${sid}`, b.id).send()).body.fileIds).toEqual([f3, f1, f2]);
  });

  it('edit sets the photo set exactly and deletes removed blobs', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const [f1, f2] = [await up(a.id), await up(a.id)];
    const made = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [f1, f2] }));
    const sid = made.body.id as string;
    // Another member editing keeps f1 (owned by someone else) and adds their own.
    const f3 = await up(b.id);
    const edited = await (api('patch', `/v1/splits/${sid}`, b.id)).send({ fileIds: [f1, f3] });
    expect(edited.status).toBe(200);
    expect(edited.body.fileIds.sort()).toEqual([f1, f3].sort());
    expect(exists(f2)).toBe(false);
    expect(await sql('select 1 from files where id = ?', [f2])).toHaveLength(0);
    expect(exists(f1)).toBe(true);
    // Re-sending the same set changes nothing.
    expect((await api('patch', `/v1/splits/${sid}`, a.id).send({ fileIds: [f1, f3] })).body.fileIds).toHaveLength(2);
    expect(exists(f1) && exists(f3)).toBe(true);
    // An edit without fileIds leaves photos alone; an empty list removes them all.
    expect((await (api('patch', `/v1/splits/${sid}`, a.id)).send({ note: 'x' })).body.fileIds).toHaveLength(2);
    expect((await (api('patch', `/v1/splits/${sid}`, a.id)).send({ fileIds: [] })).body.fileIds).toEqual([]);
    expect(exists(f1) || exists(f3)).toBe(false);
  });

  it('deleting a split deletes its photos', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const id = await up(a.id);
    const made = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [id] }));
    expect((await api('delete', `/v1/splits/${made.body.id}`, b.id)).status).toBe(204);
    expect(exists(id)).toBe(false);
    expect((await (api('get', `/v1/splits/${made.body.id}`, a.id)).send()).body.fileIds).toEqual([]);
  });
});

describe('group photo', () => {
  it('can be set at create, replaced (old one deleted), kept, and removed', async () => {
    const [a, b] = [await user(), await user()];
    await group(a, b);
    const f1 = await up(a.id, 'group_photo');
    const created = await (api('post', '/v1/groups', a.id)).send({ name: 'Trip', memberUserIds: [], photoFileId: f1 });
    expect(created.status).toBe(201);
    expect(created.body.photoFileId).toBe(f1);
    const gid = created.body.id as string;
    expect((await get(a.id, f1)).status).toBe(200);

    const patch = async (photoFileId: string | null) => (api('patch', `/v1/groups/${gid}`, a.id)).send({ photoFileId });
    // Re-sending the current photo changes nothing.
    expect((await patch(f1)).body.photoFileId).toBe(f1);
    expect(exists(f1)).toBe(true);
    const f2 = await up(a.id, 'group_photo');
    expect((await patch(f2)).body.photoFileId).toBe(f2);
    expect(exists(f1)).toBe(false);
    expect(exists(f2)).toBe(true);
    // Someone else's file, a split photo and an attached file are refused.
    expect((await patch(await up(b.id, 'group_photo'))).body.error).toBe('invalid_file');
    expect((await patch(await up(a.id, 'split_photo'))).body.error).toBe('invalid_file');
    const res = await patch(null);
    expect(res.body.photoFileId).toBeNull();
    expect(exists(f2)).toBe(false);
    // Removing when there is none is fine.
    expect((await patch(null)).status).toBe(200);
    expect((await (api('post', '/v1/groups', a.id)).send({ name: 'X', memberUserIds: [], photoFileId: f2 })).body.error).toBe('invalid_file');
  });

  it('a file attached to one group cannot become another group photo', async () => {
    const a = await user();
    const f = await up(a.id, 'group_photo');
    const g1 = await (api('post', '/v1/groups', a.id)).send({ name: 'One', memberUserIds: [], photoFileId: f });
    expect(g1.status).toBe(201);
    const g2 = await (api('post', '/v1/groups', a.id)).send({ name: 'Two', memberUserIds: [] });
    const res = await (api('patch', `/v1/groups/${g2.body.id}`, a.id)).send({ photoFileId: f });
    expect(res.body.error).toBe('invalid_file');
  });

  it('deleting a group deletes its photo and its splits photos', async () => {
    const [a, b] = [await user(), await user()];
    const created = await (api('post', '/v1/groups', a.id)).send({ name: 'Gone', memberUserIds: [], photoFileId: await up(a.id, 'group_photo') });
    const gid = created.body.id as string;
    const photo = created.body.photoFileId as string;
    await sql('insert into group_members (id, created_at, updated_at, group_id, user_id) values (gen_random_uuid(), now(), now(), ?, ?)', [gid, b.id]);
    const sp = await up(a.id);
    const made = await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [sp] }));
    expect(made.status).toBe(201);
    // Settle up so the group may be deleted.
    expect((await (api('post', '/v1/settlements', b.id)).send({ withUserId: a.id, groupId: gid, paise: 5000, direction: 'paid' })).status).toBe(201);
    expect((await api('delete', `/v1/groups/${gid}`, a.id)).status).toBe(204);
    expect(exists(photo)).toBe(false);
    expect(exists(sp)).toBe(false);
    expect(await sql('select 1 from files where id in (?, ?)', [photo, sp])).toHaveLength(0);
    expect((await sql('select photo_file_id from groups where id = ?', [gid]))[0].photo_file_id).toBeNull();
  });

  it('the last member leaving deletes the group photo', async () => {
    const a = await user();
    const created = await (api('post', '/v1/groups', a.id)).send({ name: 'Solo', memberUserIds: [], photoFileId: await up(a.id, 'group_photo') });
    const photo = created.body.photoFileId as string;
    expect((await api('delete', `/v1/groups/${created.body.id}/members/${a.id}`, a.id)).status).toBe(204);
    expect(exists(photo)).toBe(false);
    // Leaving a group that stays keeps its photo.
    const b = await user();
    const gid = await group(a, b);
    const keep = await up(a.id, 'group_photo');
    await (api('patch', `/v1/groups/${gid}`, a.id)).send({ photoFileId: keep });
    expect((await api('delete', `/v1/groups/${gid}/members/${b.id}`, b.id)).status).toBe(204);
    expect(exists(keep)).toBe(true);
  });
});

describe('purge', () => {
  it('purge removes unattached files older than 24 h, keeps attached and fresh ones', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const old = await up(a.id);
    const fresh = await up(a.id);
    const attached = await up(a.id);
    await (api('post', '/v1/splits', a.id)).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [attached] }));
    const gone = await user();
    const orphan = await up(gone.id);
    await sql("update users set deleted_at = now() where id = ?", [gone.id]);
    const ago = (h: number) => new Date(Date.now() - h * 3600_000).toISOString();
    await sql('update files set created_at = ? where id in (?, ?)', [ago(25), old, attached]);
    const removed = await purgeUnattachedFiles(em(), blobs, new Date());
    expect(removed).toBeGreaterThanOrEqual(2);
    expect(exists(old)).toBe(false);
    expect(exists(orphan)).toBe(false);
    expect(exists(fresh)).toBe(true);
    expect(exists(attached)).toBe(true);
    expect(await sql('select 1 from files where id in (?, ?)', [old, orphan])).toHaveLength(0);
    expect(await sql('select 1 from files where id in (?, ?)', [fresh, attached])).toHaveLength(2);
    expect(await purgeUnattachedFiles(em(), blobs, new Date())).toBe(0);
  });

  it('runs hourly through pg-boss', async () => {
    const boss: PgBoss = await startJobs(t.db.config);
    const info = vi.spyOn(console, 'info').mockImplementation(() => undefined);
    try {
      await registerFileJobs(boss, t.db.orm, blobs);
      await boss.send(FILE_PURGE_QUEUE, {});
      await vi.waitFor(() => expect(info).toHaveBeenCalledWith('files_purge', { removed: expect.any(Number) }), { timeout: 10_000 });
      expect(info).toHaveBeenCalledWith('bank_samples_purge', { cleared: 0 });
      expect((await boss.getSchedules()).map((s) => [s.name, s.cron])).toContainEqual([FILE_PURGE_QUEUE, FILE_PURGE_CRON]);
    } finally {
      info.mockRestore();
      await boss.stop({ graceful: false });
    }
  });
});

describe('account deletion', () => {
  it('deleting the account removes owned files', async () => {
    const uid = 'files-del-1';
    const phoneNumber = '+919655511111';
    const si = await request(t.app)
      .post('/v1/auth/firebase')
      .send({ idToken: fbToken({ uid, phoneNumber }), deviceId: 'files-dev', devicePlatform: 'android' });
    expect(si.status).toBe(200);
    const id = si.body.user.id as string;
    tokens.set(id, `Bearer ${si.body.accessToken}`);
    const mine = await up(id);
    const photo = await up(id, 'group_photo');
    const g = await (api('post', '/v1/groups', id)).send({ name: 'Mine', memberUserIds: [], photoFileId: photo });
    const other = await user();
    const kept = await up(other.id);
    const del = await request(t.app)
      .delete('/v1/me')
      .set('Authorization', `Bearer ${si.body.accessToken}`)
      .send({ recentIdToken: fbToken({ uid, phoneNumber, authAgeSec: 30 }) });
    expect(del.status).toBe(204);
    // Removed after the reply, which does not wait for the store.
    await vi.waitFor(async () => expect(await sql('select 1 from files where owner_id = ?', [id])).toHaveLength(0));
    expect(exists(mine)).toBe(false);
    expect(exists(photo)).toBe(false);
    expect(g.status).toBe(201);
    expect(exists(kept)).toBe(true);
  });

  it('a store failure leaves nothing others can read, and the purge finishes it; their photos stay', async () => {
    const uid = 'files-del-2';
    const phoneNumber = '+919655522222';
    const si = await request(t.app)
      .post('/v1/auth/firebase')
      .send({ idToken: fbToken({ uid, phoneNumber }), deviceId: 'files-dev-2', devicePlatform: 'android' });
    const id = si.body.user.id as string;
    tokens.set(id, `Bearer ${si.body.accessToken}`);
    const other = await user();
    const gid = await group({ id }, other);
    const groupPhoto = await up(id, 'group_photo');
    expect((await api('patch', `/v1/groups/${gid}`, id).send({ photoFileId: groupPhoto })).status).toBe(200);
    const mine = await up(id);
    const theirs = await up(other.id);
    const a = await api('post', '/v1/splits', id).send(splitBody(id, other.id, { groupId: gid, fileIds: [mine] }));
    const b = await api('post', '/v1/splits', other.id).send(splitBody(other.id, id, { groupId: gid, fileIds: [theirs] }));
    expect([a.status, b.status]).toEqual([201, 201]);
    // Readable until the deletion.
    expect((await get(other.id, mine)).status).toBe(200);
    expect((await get(other.id, groupPhoto)).status).toBe(200);

    const errs = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const del = vi.spyOn(blobs, 'delete').mockRejectedValueOnce(new Error('s3 down'));
    try {
      const res = await request(t.app)
        .delete('/v1/me')
        .set('Authorization', `Bearer ${si.body.accessToken}`)
        .send({ recentIdToken: fbToken({ uid, phoneNumber, authAgeSec: 30 }) });
      expect(res.status).toBe(204);
      // Unreadable at once, whether or not the removal has run.
      expect((await get(other.id, mine)).status).toBe(404);
      expect((await get(other.id, groupPhoto)).status).toBe(404);
      await vi.waitFor(() => expect(errs).toHaveBeenCalledWith('after_delete_failed', expect.anything()));
    } finally {
      del.mockRestore();
      errs.mockRestore();
    }
    expect((await sql('select photo_file_id from groups where id = ?', [gid]))[0].photo_file_id).toBeNull();
    expect((await get(other.id, theirs)).status).toBe(200);
    await purgeUnattachedFiles(em(), blobs, new Date());
    expect(exists(mine) || exists(groupPhoto)).toBe(false);
    expect(exists(theirs)).toBe(true);
  });
});

describe('failing storage', () => {
  it('a failing blob delete still commits the delete, the file is unreadable, and the purge removes it later', async () => {
    const [a, b] = [await user(), await user()];
    const gid = await group(a, b);
    const errs = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const del = vi.spyOn(blobs, 'delete').mockRejectedValue(new Error('s3 down'));
    try {
      const sp = await up(a.id);
      const made = await api('post', '/v1/splits', a.id).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [sp] }));
      expect((await api('delete', `/v1/splits/${made.body.id}`, b.id)).status).toBe(204);
      expect(errs).toHaveBeenCalledWith('files_remove_failed', { count: 1 });
      // Detached in the transaction: nobody but the uploader can read it, and the row is still there for the purge.
      expect((await get(b.id, sp)).status).toBe(404);
      expect(await sql('select 1 from files where id = ? and split_id is null', [sp])).toHaveLength(1);

      const photo = await up(a.id, 'group_photo');
      const g = await api('post', '/v1/groups', a.id).send({ name: 'Down', memberUserIds: [], photoFileId: photo });
      expect((await api('delete', `/v1/groups/${g.body.id}`, a.id)).status).toBe(204);
      expect(await sql('select 1 from files where id = ? and group_id is null', [photo])).toHaveLength(1);
      // Edit and group-photo replace: the blob delete fails after commit, the request still succeeds.
      const sp2 = await up(a.id);
      const made2 = await api('post', '/v1/splits', a.id).send(splitBody(a.id, b.id, { groupId: gid, fileIds: [sp2] }));
      expect((await api('patch', `/v1/splits/${made2.body.id}`, a.id).send({ fileIds: [] })).status).toBe(200);
      const g2 = await api('post', '/v1/groups', a.id).send({ name: 'Swap', memberUserIds: [], photoFileId: await up(a.id, 'group_photo') });
      const next = await up(a.id, 'group_photo');
      expect((await api('patch', `/v1/groups/${g2.body.id}`, a.id).send({ photoFileId: next })).status).toBe(200);
      expect(errs).toHaveBeenCalledTimes(4);
      del.mockRestore();
      await sql('update files set created_at = ? where id in (?, ?)', [new Date(Date.now() - 25 * 3600_000).toISOString(), sp, photo]);
      expect(await purgeUnattachedFiles(em(), blobs, new Date())).toBeGreaterThanOrEqual(2);
      expect(exists(sp) || exists(photo)).toBe(false);
    } finally {
      del.mockRestore();
      errs.mockRestore();
    }
  });
});

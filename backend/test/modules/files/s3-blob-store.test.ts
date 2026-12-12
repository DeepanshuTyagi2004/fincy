import { DeleteObjectCommand, GetObjectCommand, PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { loadConfig } from '../../../src/config.js';
import { createBlobStore } from '../../../src/modules/files/blob-factory.js';
import { DiskBlobStore } from '../../../src/modules/files/blob-store.js';
import { S3BlobStore, type S3Sender } from '../../../src/modules/files/s3-blob-store.js';

function fake(reply: (command: unknown) => unknown = () => ({})) {
  const sent: unknown[] = [];
  const client: S3Sender = {
    async send(command) {
      sent.push(command);
      const out = reply(command);
      if (out instanceof Error) throw out;
      return out;
    },
  };
  return { client, sent };
}

describe('S3BlobStore', () => {
  it('s3 store put/get/delete map to PutObject/GetObject/DeleteObject with SSE AES256 and NoSuchKey -> null', async () => {
    const bytes = Buffer.from([1, 2, 3]);
    const { client, sent } = fake((c) => (c instanceof GetObjectCommand ? { Body: { transformToByteArray: async () => new Uint8Array(bytes) } } : {}));
    const store = new S3BlobStore(client, 'fincy-private');

    await store.put('files/abc', bytes, 'image/png');
    const put = sent[0] as PutObjectCommand;
    expect(put).toBeInstanceOf(PutObjectCommand);
    expect(put.input).toEqual({ Bucket: 'fincy-private', Key: 'files/abc', Body: bytes, ContentType: 'image/png', ServerSideEncryption: 'AES256' });

    expect(await store.get('files/abc')).toEqual(bytes);
    const get = sent[1] as GetObjectCommand;
    expect(get).toBeInstanceOf(GetObjectCommand);
    expect(get.input).toEqual({ Bucket: 'fincy-private', Key: 'files/abc' });

    await store.delete('files/abc');
    const del = sent[2] as DeleteObjectCommand;
    expect(del).toBeInstanceOf(DeleteObjectCommand);
    expect(del.input).toEqual({ Bucket: 'fincy-private', Key: 'files/abc' });

    const missing = new S3BlobStore(fake(() => Object.assign(new Error('gone'), { name: 'NoSuchKey' })).client, 'b');
    expect(await missing.get('files/nope')).toBeNull();
  });

  it('rethrows other S3 errors', async () => {
    const store = new S3BlobStore(fake(() => Object.assign(new Error('denied'), { name: 'AccessDenied' })).client, 'b');
    await expect(store.get('files/x')).rejects.toThrow('denied');
  });
});

describe('DiskBlobStore', () => {
  it('stores, reads and deletes; a missing key reads as null and deletes quietly', async () => {
    const dir = await mkdtemp(join(tmpdir(), 'fincy-disk-'));
    try {
      const store = new DiskBlobStore(dir);
      await store.put('files/one', Buffer.from('hi'), 'image/png');
      expect((await store.get('files/one'))?.toString()).toBe('hi');
      await store.delete('files/one');
      expect(await store.get('files/one')).toBeNull();
      await store.delete('files/one');
      // A directory is not a blob: other read errors surface.
      await store.put('files/two', Buffer.from('x'), 'image/png');
      await expect(store.get('files')).rejects.toThrow();
    } finally {
      await rm(dir, { recursive: true, force: true });
    }
  });

  it('keeps keys inside its directory', async () => {
    const dir = await mkdtemp(join(tmpdir(), 'fincy-disk-'));
    try {
      const store = new DiskBlobStore(dir);
      await expect(store.put('../escape', Buffer.from('x'), 'image/png')).rejects.toThrow('invalid_blob_key');
      await expect(store.get('/etc/passwd')).rejects.toThrow('invalid_blob_key');
    } finally {
      await rm(dir, { recursive: true, force: true });
    }
  });
});

describe('createBlobStore', () => {
  it('picks S3 when BLOB_BUCKET is set, otherwise a local directory', () => {
    const disk = loadConfig({ NODE_ENV: 'test' });
    expect(disk.BLOB_DIR).toBe('var/blobs');
    expect(disk.BLOB_REGION).toBe('ap-south-1');
    expect(createBlobStore(disk)).toBeInstanceOf(DiskBlobStore);
    const s3 = loadConfig({ NODE_ENV: 'test', BLOB_BUCKET: 'b', BLOB_REGION: 'eu-west-1', BLOB_DIR: '/tmp/x' });
    expect(s3.BLOB_REGION).toBe('eu-west-1');
    expect(createBlobStore(s3)).toBeInstanceOf(S3BlobStore);
    expect(S3Client).toBeDefined();
  });
});

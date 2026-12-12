import { S3Client } from '@aws-sdk/client-s3';
import type { Config } from '../../config.js';
import { DiskBlobStore, type BlobStore } from './blob-store.js';
import { S3BlobStore } from './s3-blob-store.js';

/** S3 when `BLOB_BUCKET` is set (credentials from the environment or role), otherwise a local directory. */
export function createBlobStore(config: Pick<Config, 'BLOB_DIR' | 'BLOB_BUCKET' | 'BLOB_REGION'>): BlobStore {
  if (config.BLOB_BUCKET !== undefined) {
    return new S3BlobStore(new S3Client({ region: config.BLOB_REGION }), config.BLOB_BUCKET);
  }
  return new DiskBlobStore(config.BLOB_DIR);
}

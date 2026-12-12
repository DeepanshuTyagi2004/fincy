import express, { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';
import type { BlobStore } from './blob-store.js';
import { canReadFile, createFile, IMAGE_TYPES, parseFileKind } from './files.service.js';

export const MAX_FILE_BYTES = 5 * 1024 * 1024;

/** `POST /files` (raw image, `X-File-Kind` header) and `GET /files/:id`. Mounted inside `v1Router`. */
export function filesRouter(blobs: BlobStore): Router {
  const router = Router();
  router.use('/files', requireAuth);

  // The raw parser is scoped to this route (the global parser only reads JSON). Over 5 MB gives 413.
  router.post(
    '/files',
    rateLimit('file_upload', 30, 60, (req) => req.userId!),
    express.raw({ type: [...IMAGE_TYPES], limit: MAX_FILE_BYTES }),
    async (req, res) => {
      const kind = parseFileKind(req.header('x-file-kind'));
      // No raw body means no allowed image content type (or an empty body).
      if (!Buffer.isBuffer(req.body)) throw new HttpError(400, 'invalid_file');
      res.status(201).json(await createFile(req.em, blobs, req.userId!, kind, req.is([...IMAGE_TYPES]) as string, req.body));
    },
  );

  router.get('/files/:id', async (req, res) => {
    const id = z.uuid().safeParse(req.params.id);
    if (!id.success) throw new HttpError(404, 'not_found');
    const file = await canReadFile(req.em, req.userId!, id.data);
    const bytes = file === null ? null : await blobs.get(file.storageKey);
    if (file === null || bytes === null) throw new HttpError(404, 'not_found');
    res
      .set({
        'Content-Type': file.contentType,
        'Cache-Control': 'private, max-age=31536000, immutable',
        'X-Content-Type-Options': 'nosniff',
      })
      .send(bytes);
  });

  return router;
}

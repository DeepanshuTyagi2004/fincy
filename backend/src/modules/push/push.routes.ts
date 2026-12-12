import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import '../../http/request-context.js';
import { PUSH_PLATFORMS } from './push.entity.js';
import { deletePushToken, upsertPushToken } from './push.service.js';

const putBody = z
  .object({ deviceId: z.string().trim().min(1).max(255), token: z.string().min(1).max(4096), platform: z.enum(PUSH_PLATFORMS) })
  .strict();
const deleteBody = z.object({ deviceId: z.string().trim().min(1).max(255) }).strict();

/** Mounted at `/v1/me/push-token`. The token is never echoed back or logged. */
export function pushRouter(): Router {
  const router = Router();
  router.use(requireAuth);

  router.put('/', async (req, res) => {
    const body = putBody.safeParse(req.body);
    if (!body.success) throw new HttpError(400, 'bad_request');
    await upsertPushToken(req.em, req.userId!, body.data.deviceId, body.data.token, body.data.platform);
    res.status(204).end();
  });

  router.delete('/', async (req, res) => {
    const body = deleteBody.safeParse(req.body);
    if (!body.success) throw new HttpError(400, 'bad_request');
    await deletePushToken(req.em, req.userId!, body.data.deviceId);
    res.status(204).end();
  });

  return router;
}

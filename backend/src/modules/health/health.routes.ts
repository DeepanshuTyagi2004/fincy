import { Router } from 'express';
import { HttpError } from '../../http/errors.js';
import '../../http/request-context.js';

export const healthRouter = Router();

/** Liveness: the process is up. */
healthRouter.get('/', (_req, res) => {
  res.json({ status: 'ok' });
});

/** Readiness: the database answers. Mounted only where `req.em` exists. */
healthRouter.get('/ready', async (req, res) => {
  try {
    await req.em.getConnection().execute('select 1');
  } catch {
    throw new HttpError(503, 'unavailable');
  }
  res.json({ status: 'ok' });
});

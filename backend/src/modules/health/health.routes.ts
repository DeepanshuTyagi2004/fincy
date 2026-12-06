import { Router } from 'express';
import { HttpError } from '../../http/errors.js';
import '../../http/request-context.js';

/** Liveness: the process is up. No database, so it works at the top level. */
export const livenessRouter = Router();
livenessRouter.get('/', (_req, res) => {
  res.json({ status: 'ok' });
});

/** Under `/v1`: liveness plus readiness. */
export const healthRouter = Router();
healthRouter.use(livenessRouter);

/** Readiness: the database answers. Mounted only where `req.em` exists. */
healthRouter.get('/ready', async (req, res) => {
  try {
    await req.em.getConnection().execute('select 1');
  } catch {
    throw new HttpError(503, 'unavailable');
  }
  res.json({ status: 'ok' });
});

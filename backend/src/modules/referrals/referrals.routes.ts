import { Router } from 'express';
import '../../http/request-context.js';
import { referralStats } from './referrals.service.js';

/** Mounted by `splitsRouter` (which applies `requireAuth` to `/referrals`). */
export function referralsRouter(): Router {
  const router = Router();
  router.get('/referrals/me', async (req, res) => {
    res.json(await referralStats(req.em, req.userId!));
  });
  return router;
}

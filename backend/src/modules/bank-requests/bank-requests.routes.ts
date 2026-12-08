import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';

const Body = z.object({ bankName: z.string().trim().min(2).max(80) }).strict();

/** Trimmed, lower-cased, inner whitespace collapsed to single spaces. */
export function bankKey(bankName: string): string {
  return bankName.trim().toLowerCase().replace(/\s+/g, ' ');
}

export function bankRequestsRouter(): Router {
  const router = Router();
  router.use(requireAuth);

  router.post('/', rateLimit('bank-request', 5, 86400, (req) => req.userId!), async (req, res) => {
    const body = Body.safeParse(req.body);
    if (!body.success) throw new HttpError(400, 'invalid_request');
    await req.em.getConnection().execute(
      `insert into bank_requests (id, created_at, updated_at, user_id, bank_name, bank_key)
       values (gen_random_uuid(), now(), now(), ?, ?, ?)`,
      [req.userId!, body.data.bankName, bankKey(body.data.bankName)],
    );
    res.status(204).end();
  });

  return router;
}

import type { EntityManager } from '@mikro-orm/postgresql';
import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';

/**
 * The phone masks a sample before sending it (digits become `0`, links and IDs become placeholders). This is the
 * server's own check that it did: no digit but `0`, no `@`, no link, no control characters. A link is `http`,
 * `www`, a name with a common domain ending, or a dotted name followed by a path. Bank wording such as
 * `Avl.Bal` is not a link.
 */
function isMasked(text: string): boolean {
  // NFKC folds full-width and circled forms; format characters (zero-width) must not split a match.
  const plain = text.normalize('NFKC').replace(/\p{Cf}/gu, '');
  return !(
    /[^\P{N}0]/u.test(plain) ||
    /[^\P{Cc}\t\n\r]/u.test(plain) ||
    /@|http|www/i.test(plain) ||
    /[\p{L}0-]+\.(?:com|in|net|org|co|io|ly|me|gl|to|cc|gd|ai|info|biz|app|link|xyz|site|online|top|page|bank|sbi)(?![\p{L}0])/iu.test(plain) ||
    /\.\p{L}{2,}\//u.test(plain)
  );
}

const masked = (max: number) => z.string().trim().min(1).max(max).refine(isMasked).optional();

const Body = z
  .object({ bankName: z.string().trim().min(2).max(80), sample: masked(500), sender: masked(12) })
  .strict();

/** Trimmed, lower-cased, inner whitespace collapsed to single spaces. */
export function bankKey(bankName: string): string {
  return bankName.trim().toLowerCase().replace(/\s+/g, ' ');
}

/** A sample and its sender code are kept this long; the request itself stays. */
const SAMPLE_RETENTION_MS = 180 * 24 * 60 * 60 * 1000;

/** Removes samples and senders older than 180 days. Runs in the hourly purge job. Returns how many requests. */
export async function purgeBankSamples(em: EntityManager, now: Date): Promise<number> {
  const cleared = await em.execute(
    `update bank_requests set sample = null, sender = null, updated_at = now()
      where (sample is not null or sender is not null) and created_at < ? returning id`,
    [new Date(now.getTime() - SAMPLE_RETENTION_MS).toISOString()] as never[],
  );
  return (cleared as unknown[]).length;
}

export function bankRequestsRouter(): Router {
  const router = Router();
  router.use(requireAuth);

  router.post('/', rateLimit('bank-request', 5, 86400, (req) => req.userId!), async (req, res) => {
    const body = Body.safeParse(req.body);
    if (!body.success) throw new HttpError(400, 'invalid_request');
    await req.em.getConnection().execute(
      `insert into bank_requests (id, created_at, updated_at, user_id, bank_name, bank_key, sample, sender)
       values (gen_random_uuid(), now(), now(), ?, ?, ?, ?, ?)`,
      [req.userId!, body.data.bankName, bankKey(body.data.bankName), body.data.sample ?? null, body.data.sender ?? null],
    );
    res.status(204).end();
  });

  return router;
}

import type { EntityManager } from '@mikro-orm/postgresql';
import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';

/**
 * The phone masks a sample before sending it (digits become `0`, links and IDs become placeholders). This is the
 * server's own check that it did: no digit but `0`, no `@`, no control characters and no link. A link is `http`,
 * `www`, `://`, or a dot with no space before the next letter: the phone writes a space after every such dot, so
 * bank wording reaches here as `Avl. Bal`.
 */
function isMasked(text: string): boolean {
  // NFKC folds full-width and circled forms; format characters (zero-width) must not split a match. NFKC keeps
  // the ideographic full stop, which browsers read as a dot.
  const plain = text
    .normalize('NFKC')
    .replace(/\p{Cf}/gu, '')
    .replace(/[\u3002\u06D4\u0701\u0702\u30FB\u00B7\uA4F8\uA60E]/gu, '.');
  return !(
    /[^\P{N}0]/u.test(plain) ||
    /[^\P{Cc}\t\n\r]/u.test(plain) ||
    /@|http|www|:\/\//i.test(plain) ||
    /[\p{L}\p{M}0-]\.\p{L}/u.test(plain)
  );
}

const Sample = z.string().trim().min(1).max(500).refine(isMasked).optional();

const Body = z.object({ bankName: z.string().trim().min(2).max(80), sample: Sample }).strict();

/** Trimmed, lower-cased, inner whitespace collapsed to single spaces. */
export function bankKey(bankName: string): string {
  return bankName.trim().toLowerCase().replace(/\s+/g, ' ');
}

/** A sample is kept this long; the request itself stays. */
const SAMPLE_RETENTION_MS = 180 * 24 * 60 * 60 * 1000;

/** Removes samples older than 180 days. Runs in the hourly purge job. Returns how many requests. */
export async function purgeBankSamples(em: EntityManager, now: Date): Promise<number> {
  const cleared = await em.execute(
    `update bank_requests set sample = null, updated_at = now()
      where sample is not null and created_at < ? returning id`,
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
    // An access token outlives its account by a few minutes: nothing is stored for a deleted one. The row
    // lock waits out a deletion in progress, whose cleanup would otherwise miss this request.
    const stored = await req.em.execute<unknown[]>(
      `insert into bank_requests (id, created_at, updated_at, user_id, bank_name, bank_key, sample)
       select gen_random_uuid(), now(), now(), id, ?, ?, ?
         from users where id = ? and deleted_at is null for share
       returning id`,
      [body.data.bankName, bankKey(body.data.bankName), body.data.sample ?? null, req.userId!],
    );
    if (stored.length === 0) throw new HttpError(401, 'unauthorized');
    res.status(204).end();
  });

  return router;
}

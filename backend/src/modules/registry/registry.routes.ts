import { Router, type Request } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';
import { UserSchema } from '../users/user.entity.js';
import { REGISTRY_CATEGORIES } from './registry.entity.js';
import { UPI_HASH_PATTERN, storageKey } from './upi-hash.js';

/** Suggestions appear only once this many distinct users voted (decision #24). */
export const MIN_VOTERS = 5;
const TOP_N = 5;

const upiHash = z.string().regex(UPI_HASH_PATTERN);
const VoteBody = z.object({ upiHash, category: z.enum(REGISTRY_CATEGORIES) }).strict();

export interface RegistrySuggestion {
  total: number;
  top?: { category: string; share: number }[];
}

/**
 * Shares are `Math.round(count * 100 / total)` per category, so they can sum to
 * 99-101 (3/3/1 of 7 gives 43, 43, 14). Clients show them as independent
 * percentages. Clients read `{ total: 0 }` as "no suggestion yet".
 *
 * Pure: counts per category (one vote per user, so counts sum to distinct
 * voters) -> response. Below the threshold nothing about the votes is
 * returned, not even the count, because 1-4 voters could be identified.
 */
export function summarise(counts: { category: string; count: number }[]): RegistrySuggestion {
  const total = counts.reduce((sum, row) => sum + row.count, 0);
  if (total < MIN_VOTERS) return { total: 0 };
  const top = [...counts]
    .sort((a, b) => b.count - a.count || a.category.localeCompare(b.category))
    .slice(0, TOP_N)
    .map((row) => ({ category: row.category, share: Math.round((row.count * 100) / total) }));
  return { total, top };
}

/** Loads the caller and enforces the server-side opt-in (403 otherwise). */
async function requireOptedIn(req: Request): Promise<void> {
  const user = await req.em.findOne(UserSchema, { id: req.userId!, deletedAt: null });
  if (user === null) throw new HttpError(401, 'unauthorized');
  if (!user.registryOptIn) throw new HttpError(403, 'registry_opt_in_required');
}

export function registryRouter(): Router {
  const router = Router();
  router.use(requireAuth);

  router.post('/votes', rateLimit('registry-vote', 30, 60, (req) => req.userId!), async (req, res) => {
    const body = VoteBody.safeParse(req.body);
    if (!body.success) throw new HttpError(400, 'invalid_request');
    const userId = req.userId!;
    await requireOptedIn(req);
    const key = storageKey(req.app.locals.config.REGISTRY_PEPPER, body.data.upiHash);
    // Atomic upsert: concurrent first votes cannot hit the unique constraint.
    await req.em.getConnection().execute(
      `insert into registry_votes (id, created_at, updated_at, user_id, upi_hash, category)
       values (gen_random_uuid(), now(), now(), ?, ?, ?)
       on conflict (user_id, upi_hash) do update set category = excluded.category, updated_at = now()`,
      [userId, key, body.data.category],
    );
    res.status(204).end();
  });

  router.get('/:upiHash', rateLimit('registry-read', 60, 60, (req) => req.userId!), async (req, res) => {
    const hash = upiHash.safeParse(req.params.upiHash);
    if (!hash.success) throw new HttpError(400, 'invalid_request');
    await requireOptedIn(req);
    const key = storageKey(req.app.locals.config.REGISTRY_PEPPER, hash.data);
    // Only voters who are still opted in count toward k and the shares.
    const rows = await req.em.getConnection().execute<{ category: string; count: string }[]>(
      `select v.category, count(*) as count from registry_votes v
       join users u on u.id = v.user_id and u.registry_opt_in and u.deleted_at is null
       where v.upi_hash = ? group by v.category`,
      [key],
    );
    res.json(summarise(rows.map((r) => ({ category: r.category, count: Number(r.count) }))));
  });

  return router;
}

import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';
import { billingEntitlements } from '../billing/entitlements.js';
import type { EntitlementPort } from '../ports.js';
import { referralsRouter } from '../referrals/referrals.routes.js';
import { createInvite, joinByCode, revokeInvite } from './invites.service.js';
import {
  balances,
  createGroup,
  createSettlement,
  createSplit,
  getGroup,
  issueTicket,
  listGroups,
} from './splits.service.js';

export interface SplitsDeps {
  entitlements?: EntitlementPort;
  now?: () => Date;
}

const PAISE = z.number().int().min(1).max(1_000_000_000);

// Members are Fincy user ids only: a phone or name-only member fails `uuid`
// (or `.strict()`), so it never reaches the server (decisions #25, #43).
const groupBody = z
  .object({ name: z.string().trim().min(1).max(60), memberUserIds: z.array(z.uuid()).max(50) })
  .strict();

const splitBody = z
  .object({
    groupId: z.uuid().optional(),
    paise: PAISE,
    note: z.string().trim().max(200).optional(),
    payerUserId: z.uuid(),
    shares: z.array(z.object({ userId: z.uuid(), paise: z.number().int().min(0).max(1_000_000_000) }).strict()).min(1).max(50),
    ticket: z.uuid().optional(),
    waited: z.boolean().optional(),
  })
  .strict();

const joinBody = z.object({ code: z.string().trim().min(1).max(32) }).strict();

const settlementBody = z
  .object({ withUserId: z.uuid(), groupId: z.uuid().optional(), paise: PAISE, direction: z.enum(['paid', 'received']) })
  .strict();

function parse<T>(schema: z.ZodType<T>, data: unknown): T {
  const result = schema.safeParse(data);
  if (!result.success) throw new HttpError(400, 'bad_request');
  return result.data;
}

/** Groups, splits, balances, settlements, referrals. Mounted inside `v1Router`. */
export function splitsRouter(deps: SplitsDeps = {}): Router {
  const entitlements = deps.entitlements ?? billingEntitlements;
  const now = deps.now ?? (() => new Date());
  const router = Router();
  // Scoped by path: this router is mounted at the /v1 root next to public routes.
  router.use(['/groups', '/splits', '/balances', '/settlements', '/referrals'], requireAuth);

  router.get('/groups', async (req, res) => {
    res.json(await listGroups(req.em, req.userId!));
  });

  router.post('/groups', async (req, res) => {
    const body = parse(groupBody, req.body);
    res.status(201).json(await createGroup(req.em, req.userId!, body.name, body.memberUserIds));
  });

  // Per user and per IP: stops code guessing from one account or one network.
  router.post(
    '/groups/join',
    rateLimit('group_join_user', 10, 60, (req) => req.userId!),
    rateLimit('group_join_ip', 60, 60),
    async (req, res) => {
      const body = parse(joinBody, req.body);
      res.json(await joinByCode(req.em, req.userId!, body.code, now()));
    },
  );

  router.post('/groups/:id/invites', rateLimit('group_invite', 30, 60, (req) => req.userId!), async (req, res) => {
    const id = z.uuid().safeParse(req.params.id);
    if (!id.success) throw new HttpError(404, 'not_found');
    res.status(201).json(await createInvite(req.em, req.userId!, id.data, now()));
  });

  router.delete('/groups/:id/invites/:code', async (req, res) => {
    const id = z.uuid().safeParse(req.params.id);
    if (!id.success) throw new HttpError(404, 'not_found');
    await revokeInvite(req.em, req.userId!, id.data, String(req.params.code).toUpperCase(), now());
    res.status(204).end();
  });

  router.get('/groups/:id', async (req, res) => {
    const id = z.uuid().safeParse(req.params.id);
    if (!id.success) throw new HttpError(404, 'not_found');
    res.json(await getGroup(req.em, req.userId!, id.data));
  });

  router.post('/splits/ticket', rateLimit('split_ticket', 30, 60, (req) => req.userId!), async (req, res) => {
    res.json(await issueTicket(req.em, req.userId!, now()));
  });

  router.post('/splits', async (req, res) => {
    const body = parse(splitBody, req.body);
    res.status(201).json(await createSplit(req.em, req.userId!, body, entitlements, now()));
  });

  router.get('/balances', async (req, res) => {
    res.json(await balances(req.em, req.userId!));
  });

  router.post('/settlements', async (req, res) => {
    const body = parse(settlementBody, req.body);
    res.status(201).json(await createSettlement(req.em, req.userId!, body.withUserId, body.paise, body.direction, body.groupId));
  });

  router.use(referralsRouter());
  return router;
}

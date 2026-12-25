import { Router } from 'express';
import { z } from 'zod';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';
import type { BlobStore } from '../files/blob-store.js';
import { billingEntitlements } from '../billing/entitlements.js';
import type { EntitlementPort } from '../ports.js';
import type { SplitEvents } from '../push/push.service.js';
import { referralsRouter } from '../referrals/referrals.routes.js';
import {
  acceptInvite,
  cancelInvite,
  inviteToGroup,
  listInvites,
  rejectInvite,
  requestConnection,
  type InviteEvents,
} from './member-invites.service.js';
import { listPeople, lookupPerson } from './people.service.js';
import {
  balances,
  balanceBreakdown,
  createGroup,
  createSettlement,
  getSettlement,
  createSplit,
  deleteSettlement,
  deleteSplit,
  deleteGroup,
  getGroup,
  getSplit,
  issueTicket,
  listGroups,
  listSettlements,
  listSplits,
  removeMember,
  updateGroup,
  updateSplit,
  balanceSummary,
  splitAllowance,
} from './splits.service.js';

export interface SplitsDeps {
  entitlements?: EntitlementPort;
  now?: () => Date;
  /** Hooks called after an invite is sent or accepted (push, wired in v1). */
  inviteEvents?: InviteEvents;
  /** Hooks called after a split or settlement is saved (push, wired in v1). */
  splitEvents?: SplitEvents;
}

/** `SplitsDeps` plus the photo store `v1Router` wires in. */
export interface SplitsRouterDeps extends SplitsDeps {
  blobs: BlobStore;
  inviteEvents: InviteEvents;
  splitEvents: SplitEvents;
}

const PAISE = z.number().int().min(1).max(1_000_000_000);

// Members are Fincy user ids only: a phone or name-only member fails `uuid`
// (or `.strict()`), so it never reaches the server (decisions #25, #43).
const groupBody = z
  .object({
    name: z.string().trim().min(1).max(60),
    memberUserIds: z.array(z.uuid()).max(50),
    photoFileId: z.uuid().optional(),
    clientId: z.uuid().optional(),
  })
  .strict();

const groupPatch = z
  .object({ name: z.string().trim().min(1).max(60).optional(), photoFileId: z.uuid().nullable().optional() })
  .strict()
  .refine((b) => Object.keys(b).length > 0);

const fileIds = z.array(z.uuid()).max(4);
const shareList = z.array(z.object({ userId: z.uuid(), paise: z.number().int().min(0).max(1_000_000_000) }).strict()).min(1).max(50);

const patchBody = z
  .object({
    paise: PAISE.optional(),
    shares: shareList.optional(),
    payerUserId: z.uuid().optional(),
    note: z.string().trim().max(1000).nullable().optional(),
    occurredOn: z.string().max(10).optional(),
    fileIds: fileIds.optional(),
  })
  .strict();

const listQuery = z
  .object({
    groupId: z.uuid().optional(),
    withUserId: z.uuid().optional(),
    before: z.string().max(100).optional(),
    limit: z.coerce.number().int().min(1).max(50).default(20),
  })
  .strict();

const summaryQuery = z.object({ month: z.string().max(7) }).strict();

const splitBody = z
  .object({
    groupId: z.uuid().optional(),
    paise: PAISE,
    note: z.string().trim().max(1000).optional(),
    occurredOn: z.string().max(10).optional(),
    fileIds: fileIds.optional(),
    payerUserId: z.uuid(),
    shares: shareList,
    ticket: z.uuid().optional(),
    waited: z.boolean().optional(),
    clientId: z.uuid().optional(),
  })
  .strict();

const lookupBody = z.object({ phone: z.string().max(40) }).strict();
const userBody = z.object({ userId: z.uuid() }).strict();

const settlementBody = z
  .object({
    withUserId: z.uuid(),
    groupId: z.uuid().optional(),
    // 0 is for a settle-up without a group whose parts cancel out; the service refuses it otherwise.
    paise: z.number().int().min(0).max(1_000_000_000),
    direction: z.enum(['paid', 'received']),
    occurredOn: z.string().max(10).optional(),
    note: z.string().trim().max(200).optional(),
    clientId: z.uuid().optional(),
  })
  .strict();

function parse<T>(schema: z.ZodType<T>, data: unknown): T {
  const result = schema.safeParse(data);
  if (!result.success) throw new HttpError(400, 'bad_request');
  return result.data;
}

function splitId(raw: unknown): string {
  const id = z.uuid().safeParse(raw);
  if (!id.success) throw new HttpError(404, 'not_found');
  return id.data;
}

/** Groups, splits, balances, settlements, referrals. Mounted inside `v1Router`. */
export function splitsRouter(deps: SplitsRouterDeps): Router {
  const { blobs } = deps;
  const entitlements = deps.entitlements ?? billingEntitlements;
  const now = deps.now ?? (() => new Date());
  const events = deps.inviteEvents;
  const splitEvents = deps.splitEvents;
  const router = Router();
  // Scoped by path: this router is mounted at the /v1 root next to public routes.
  router.use(['/groups', '/splits', '/balances', '/settlements', '/referrals', '/people', '/connections', '/invites'], requireAuth);

  router.get('/groups', async (req, res) => {
    res.json(await listGroups(req.em, req.userId!));
  });

  router.post('/groups', rateLimit('invite_send', 30, 60, (req) => req.userId!), async (req, res) => {
    const body = parse(groupBody, req.body);
    res.status(201).json(await createGroup(req.em, req.userId!, body.name, body.memberUserIds, body.photoFileId, events, body.clientId));
  });

  router.post('/groups/:id/invites/users', rateLimit('invite_send', 30, 60, (req) => req.userId!), async (req, res) => {
    const body = parse(userBody, req.body);
    res.status(201).json(await inviteToGroup(req.em, req.userId!, splitId(req.params.id), body.userId, now(), events));
  });

  router.get('/groups/:id', async (req, res) => {
    const id = z.uuid().safeParse(req.params.id);
    if (!id.success) throw new HttpError(404, 'not_found');
    res.json(await getGroup(req.em, req.userId!, id.data));
  });

  router.patch('/groups/:id', async (req, res) => {
    const id = splitId(req.params.id);
    res.json(await updateGroup(req.em, blobs, req.userId!, id, parse(groupPatch, req.body)));
  });

  router.delete('/groups/:id/members/:userId', async (req, res) => {
    await removeMember(req.em, blobs, req.userId!, splitId(req.params.id), splitId(req.params.userId), now());
    res.status(204).end();
  });

  router.delete('/groups/:id', async (req, res) => {
    await deleteGroup(req.em, blobs, req.userId!, splitId(req.params.id), now());
    res.status(204).end();
  });

  router.post('/splits/ticket', rateLimit('split_ticket', 30, 60, (req) => req.userId!), async (req, res) => {
    res.json(await issueTicket(req.em, req.userId!, now()));
  });

  // Before `/splits/:id`, which would otherwise take `allowance` for a split id.
  router.get('/splits/allowance', rateLimit('split_allowance', 30, 60, (req) => req.userId!), async (req, res) => {
    res.json(await splitAllowance(req.em, req.userId!, entitlements, now()));
  });

  router.post('/splits', async (req, res) => {
    const body = parse(splitBody, req.body);
    res.status(201).json(await createSplit(req.em, req.userId!, body, entitlements, now(), splitEvents));
  });

  router.get('/splits', async (req, res) => {
    const q = parse(listQuery, req.query);
    if (q.groupId === undefined && q.withUserId === undefined) throw new HttpError(400, 'bad_request');
    res.json(await listSplits(req.em, req.userId!, q));
  });

  router.get('/splits/:id', async (req, res) => {
    res.json(await getSplit(req.em, req.userId!, splitId(req.params.id)));
  });

  router.patch('/splits/:id', async (req, res) => {
    const id = splitId(req.params.id);
    res.json(await updateSplit(req.em, blobs, req.userId!, id, parse(patchBody, req.body), now(), splitEvents));
  });

  router.delete('/splits/:id', async (req, res) => {
    await deleteSplit(req.em, blobs, req.userId!, splitId(req.params.id), now(), splitEvents);
    res.status(204).end();
  });

  router.get('/balances/summary', async (req, res) => {
    res.json(await balanceSummary(req.em, req.userId!, parse(summaryQuery, req.query).month));
  });

  router.get('/balances/breakdown', async (req, res) => {
    res.json(await balanceBreakdown(req.em, req.userId!));
  });

  router.get('/balances', async (req, res) => {
    res.json(await balances(req.em, req.userId!));
  });

  router.post('/settlements', async (req, res) => {
    const body = parse(settlementBody, req.body);
    res.status(201).json(await createSettlement(req.em, req.userId!, body, now(), splitEvents));
  });

  router.get('/settlements', async (req, res) => {
    const q = parse(listQuery, req.query);
    if (q.groupId === undefined && q.withUserId === undefined) throw new HttpError(400, 'bad_request');
    res.json(await listSettlements(req.em, req.userId!, q));
  });

  router.get('/settlements/:id', async (req, res) => {
    res.json(await getSettlement(req.em, req.userId!, splitId(req.params.id)));
  });

  router.delete('/settlements/:id', async (req, res) => {
    await deleteSettlement(req.em, req.userId!, splitId(req.params.id), now(), splitEvents);
    res.status(204).end();
  });

  // The phone number is a request body field and is never logged (the app has no request logger; errors log codes only).
  router.post(
    '/people/lookup',
    rateLimit('people_lookup_min', 20, 60, (req) => req.userId!),
    rateLimit('people_lookup_day', 200, 86400, (req) => req.userId!),
    async (req, res) => {
      res.json(await lookupPerson(req.em, req.userId!, parse(lookupBody, req.body).phone));
    },
  );

  router.get('/people', async (req, res) => {
    res.json(await listPeople(req.em, req.userId!));
  });

  router.post('/connections', rateLimit('invite_send', 30, 60, (req) => req.userId!), async (req, res) => {
    const result = await requestConnection(req.em, req.userId!, parse(userBody, req.body).userId, now(), events);
    res.status('connected' in result ? 200 : 201).json(result);
  });

  router.get('/invites', async (req, res) => {
    res.json(await listInvites(req.em, req.userId!));
  });

  router.post('/invites/:id/accept', async (req, res) => {
    res.json(await acceptInvite(req.em, req.userId!, splitId(req.params.id), now(), events));
  });

  router.post('/invites/:id/reject', async (req, res) => {
    res.json(await rejectInvite(req.em, req.userId!, splitId(req.params.id), now()));
  });

  router.delete('/invites/:id', async (req, res) => {
    await cancelInvite(req.em, req.userId!, splitId(req.params.id), now());
    res.status(204).end();
  });

  router.use(referralsRouter());
  return router;
}

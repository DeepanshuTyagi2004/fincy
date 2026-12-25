import { LockMode } from '@mikro-orm/core';
import { Router } from 'express';
import { z } from 'zod';
import { HttpError } from '../../http/errors.js';
import { UserSchema, ORB_HUES } from '../users/user.entity.js';
import { toUserDto } from '../users/user.dto.js';
import type { EntityManager } from '@mikro-orm/postgresql';
import type { FirebaseAdmin } from './firebase.js';
import { deleteAccount } from './auth.service.js';
import type { DeletionEnqueue } from './deletion-jobs.js';

const STEP_UP_MS = 5 * 60 * 1000;

const PatchBody = z.strictObject({
  name: z.string().trim().max(100).optional(),
  email: z.email().max(254).nullable().optional(),
  orbHue: z.enum(ORB_HUES).optional(),
  language: z.string().regex(/^[a-z]{2,3}(-[A-Za-z0-9]{2,8})?$/).optional(),
  splitPush: z.boolean().optional(),
});
const OptInBody = z.strictObject({ optIn: z.boolean() });
const DeleteBody = z.strictObject({ recentIdToken: z.string().min(1).max(8192) });

/** Mounted at `/v1/me` behind `requireAuth`. Every query is scoped to `req.userId`. */
export function meRouter(
  firebase: FirebaseAdmin,
  onAccountDeleted?: (em: EntityManager, userId: string) => Promise<void>,
  afterAccountDeleted?: (em: EntityManager, userId: string) => Promise<void>,
  enqueueDeletion?: DeletionEnqueue,
): Router {
  const router = Router();

  const load = async (em: EntityManager, userId: string, lockMode?: LockMode) => {
    const user = (await em.findOne(UserSchema, { id: userId, deletedAt: null } as never, lockMode ? { lockMode } : {})) as any;
    if (user === null) throw new HttpError(401, 'unauthorized');
    return user;
  };
  // Holds the row, so a deletion cannot come between the check and the write and get the name or email back.
  const save = (em: EntityManager, userId: string, change: (user: any) => void) =>
    em.transactional(async (tem) => {
      const user = await load(tem, userId, LockMode.PESSIMISTIC_WRITE);
      change(user);
      return toUserDto(user);
    });

  router.get('/', async (req, res) => {
    res.json(toUserDto(await load(req.em, req.userId!)));
  });

  router.patch('/', async (req, res) => {
    const parsed = PatchBody.safeParse(req.body);
    if (!parsed.success) throw new HttpError(400, 'invalid_request');
    const { name, email, orbHue, language, splitPush } = parsed.data;
    res.json(
      await save(req.em, req.userId!, (user) => {
        if (name !== undefined) user.name = name;
        if (email !== undefined) user.email = email;
        if (orbHue !== undefined) user.orbHue = orbHue;
        if (language !== undefined) user.language = language;
        if (splitPush !== undefined) user.splitPush = splitPush;
      }),
    );
  });

  router.patch('/registry-opt-in', async (req, res) => {
    const parsed = OptInBody.safeParse(req.body);
    if (!parsed.success) throw new HttpError(400, 'invalid_request');
    res.json(
      await save(req.em, req.userId!, (user) => {
        user.registryOptIn = parsed.data.optIn;
      }),
    );
  });

  router.delete('/', async (req, res) => {
    const parsed = DeleteBody.safeParse(req.body);
    if (!parsed.success) throw new HttpError(400, 'invalid_request');
    const user = await load(req.em, req.userId!);
    let identity;
    try {
      identity = await firebase.verifyIdToken(parsed.data.recentIdToken);
    } catch (err) {
      throw err instanceof HttpError ? err : new HttpError(401, 'invalid_credentials');
    }
    // The fresh sign-in must be this account's (by Firebase uid or by number).
    const sameAccount =
      identity.uid === user.firebaseUid || (identity.phoneNumber !== undefined && identity.phoneNumber === user.phoneE164);
    if (!sameAccount) throw new HttpError(403, 'step_up_mismatch');
    if (Date.now() - identity.authTime.getTime() > STEP_UP_MS) throw new HttpError(401, 'recent_login_required');
    // The stored uid and the step-up uid can differ: a Truecaller-only user has no stored uid, and the
    // in-app re-verify creates a Firebase user holding the number. Both go (the step-up uid was just
    // verified for this account's own number).
    const firebaseUids = [...new Set([user.firebaseUid, identity.uid].filter((uid): uid is string => uid !== null))];
    await deleteAccount(req.em, user.id, async (tem, userId) => {
      await onAccountDeleted?.(tem, userId);
      // The Play cancel and the Firebase delete run from jobs, retried until they succeed.
      await enqueueDeletion?.(tem, userId, firebaseUids);
    });
    res.status(204).end();
    // Not waited for: the account is gone, and a slow store must not make the app give up on the reply.
    // The purge job finishes what fails here.
    void afterAccountDeleted?.(req.em, user.id).catch(() => {
      console.error('after_delete_failed', { correlationId: req.correlationId });
    });
  });

  return router;
}

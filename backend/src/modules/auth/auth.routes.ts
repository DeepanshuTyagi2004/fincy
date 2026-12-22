import { createHash } from 'node:crypto';
import { Router, type Request, type RequestHandler } from 'express';
import { z } from 'zod';
import type { EntityManager } from '@mikro-orm/postgresql';
import type { Config } from '../../config.js';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import { createFirebaseVerifier, type FirebaseAdmin } from './firebase.js';
import { createTruecallerVerifier, type TruecallerVerifier } from './truecaller.js';
import * as service from './auth.service.js';
import type { DeletionEnqueue } from './deletion-jobs.js';
import { meRouter } from './me.routes.js';

export interface AuthLimits {
  ipPerMin: number;
  /** Refresh only: many signed-in phones share one carrier NAT address. */
  refreshIpPerMin: number;
  devicePerMin: number;
  phonePerHour: number;
}

export interface AuthDeps {
  firebase: FirebaseAdmin;
  truecaller: TruecallerVerifier;
  /** Called inside the sign-up transaction for a brand-new user (referral redemption lives elsewhere). */
  onNewUser?: service.OnNewUser;
  /** Called inside the account-deletion transaction, so other modules can purge their rows. */
  onAccountDeleted?: (em: EntityManager, userId: string) => Promise<void>;
  /** Queues the store and Firebase follow-ups inside the delete transaction. Without it nothing is queued. */
  enqueueDeletion?: DeletionEnqueue;
  /** Called after the deletion commits (best effort, a failure is logged and ignored). */
  afterAccountDeleted?: (em: EntityManager, userId: string) => Promise<void>;
  limits?: AuthLimits;
}

export const DEFAULT_AUTH_LIMITS: AuthLimits = { ipPerMin: 5, refreshIpPerMin: 300, devicePerMin: 10, phonePerHour: 10 };

export function defaultAuthDeps(config: Config): AuthDeps {
  return {
    firebase: createFirebaseVerifier(config),
    truecaller: createTruecallerVerifier(config),
  };
}

const deviceId = z.string().min(1).max(128);
const device = { deviceId, devicePlatform: z.enum(['android', 'ios']) };
const referralCode = z.string().min(1).max(32).optional();

const FirebaseBody = z.strictObject({ idToken: z.string().min(1).max(8192), ...device, referralCode });
const TruecallerBody = z.strictObject({
  authorizationCode: z.string().min(1).max(2048),
  codeVerifier: z.string().min(1).max(256),
  ...device,
  referralCode,
});
const RefreshBody = z.strictObject({ refreshToken: z.string().min(1).max(256), deviceId });
const LogoutBody = z.strictObject({ refreshToken: z.string().min(1).max(256) });

function parse<T>(schema: z.ZodType<T>, body: unknown): T {
  const result = schema.safeParse(body);
  if (!result.success) throw new HttpError(400, 'invalid_request');
  return result.data;
}

/** Provider failures are all the same 401; "unavailable" (not configured) passes through. */
async function verified<T>(run: () => Promise<T>): Promise<T> {
  try {
    return await run();
  } catch (err) {
    if (err instanceof HttpError) throw err;
    throw new HttpError(401, 'invalid_credentials');
  }
}

const bodyDevice = (req: Request) => {
  const id: unknown = req.body?.deviceId;
  return typeof id === 'string' && id.length > 0 && id.length <= 128 ? id : 'none';
};

/** `/v1/auth/*` and `/v1/me*`. */
export function authRouter(config: Config, deps: AuthDeps): Router {
  const router = Router();
  const limits = deps.limits ?? DEFAULT_AUTH_LIMITS;
  const ip = (name: string, perMin = limits.ipPerMin) => rateLimit(`auth-${name}-ip`, perMin, 60);
  const perDevice = (name: string) => rateLimit(`auth-${name}-device`, limits.devicePerMin, 60, bodyDevice);
  // Per number (or per provider uid when the account has no number), after the provider verified it.
  const perPhone = (name: string) =>
    rateLimit(`auth-${name}-phone`, limits.phonePerHour, 3600, (req) => res(req).locals.phoneKey);
  // Numbers are never stored in the limiter table in the clear.
  const limiterKey = (value: string) => createHash('sha256').update(`fincy-auth:${value}`).digest('hex');
  const res = (req: Request) => req.res!;

  const signInRoute = <B extends z.infer<typeof FirebaseBody> | z.infer<typeof TruecallerBody>>(
    name: string,
    schema: z.ZodType<B>,
    identify: (body: B) => Promise<service.VerifiedIdentity & { key: string }>,
  ) => {
    const verify: RequestHandler = async (req, response, next) => {
      const body = parse(schema, req.body);
      const { key, ...identity } = await identify(body);
      response.locals.body = body;
      response.locals.identity = identity;
      response.locals.phoneKey = key;
      next();
    };
    router.post(
      `/auth/${name}`,
      ip(name),
      perDevice(name),
      verify,
      perPhone(name),
      async (req, response) => {
        const body = response.locals.body as B;
        const result = await service.signIn(
          req.em,
          config,
          response.locals.identity,
          { deviceId: body.deviceId, platform: body.devicePlatform },
          body.referralCode,
          deps.onNewUser,
        );
        response.json(result);
      },
    );
  };

  signInRoute('firebase', FirebaseBody, async (body) => {
    const id = await verified(() => deps.firebase.verifyIdToken(body.idToken));
    return {
      firebaseUid: id.uid,
      ...(id.phoneNumber ? { phone: id.phoneNumber } : {}),
      ...(id.email ? { email: id.email } : {}),
      ...(id.providerIds ? { providerIds: id.providerIds } : {}),
      key: limiterKey(id.phoneNumber ?? id.uid),
    };
  });

  signInRoute('truecaller', TruecallerBody, async (body) => {
    const id = await verified(() =>
      deps.truecaller.verifyCode({ authorizationCode: body.authorizationCode, codeVerifier: body.codeVerifier }),
    );
    return { phone: id.phoneNumber, truecallerId: id.subject, key: limiterKey(id.phoneNumber) };
  });

  router.post('/auth/refresh', ip('refresh', limits.refreshIpPerMin), perDevice('refresh'), async (req, response) => {
    const body = parse(RefreshBody, req.body);
    response.json(await service.refresh(req.em, config, body.refreshToken, body.deviceId));
  });

  router.post('/auth/logout', requireAuth, async (req, response) => {
    const body = parse(LogoutBody, req.body);
    await service.logout(req.em, req.userId!, body.refreshToken);
    response.status(204).end();
  });

  router.post('/auth/logout-all', requireAuth, async (req, response) => {
    await service.logoutAll(req.em, req.userId!);
    response.status(204).end();
  });

  router.use('/me', requireAuth, meRouter(deps.firebase, deps.onAccountDeleted, deps.afterAccountDeleted, deps.enqueueDeletion));
  return router;
}

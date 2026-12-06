import { Router } from 'express';
import { z } from 'zod';
import type { Config } from '../../config.js';
import { requireAuth } from '../../http/auth.js';
import { HttpError } from '../../http/errors.js';
import { rateLimit } from '../../http/rate-limit.js';
import '../../http/request-context.js';
import { DeviceSchema } from '../users/user.entity.js';
import { signEntitlementToken } from './entitlement-token.js';
import { createBillingService } from './service.js';
import type { StoreVerifiers } from './store.js';

export interface BillingDeps {
  verifiers: StoreVerifiers;
  now?: () => Date;
}

const GoogleBody = z.strictObject({ productId: z.string().min(1).max(100), purchaseToken: z.string().min(1).max(4096) });
const AppleBody = z.strictObject({ signedTransactionInfo: z.string().min(1).max(16_384) });
const TokenBody = z.strictObject({ deviceId: z.string().min(1).max(255) });
// Pub/Sub adds fields over time (attributes, publishTime, ...), so the envelope is loose; `data` is checked.
const PushBody = z.looseObject({
  message: z.looseObject({ messageId: z.string().min(1).max(255), data: z.string().min(1).max(100_000) }),
});
const AppleHook = z.strictObject({ signedPayload: z.string().min(1).max(100_000) });

function parse<T>(schema: z.ZodType<T>, body: unknown): T {
  const result = schema.safeParse(body);
  if (!result.success) throw new HttpError(400, 'bad_request');
  return result.data;
}

/** The Pub/Sub push must carry an OIDC token for our audience from our service account. */
async function checkPush(config: Config, verifiers: StoreVerifiers, header: string | undefined): Promise<void> {
  const bearer = /^Bearer (\S+)$/.exec(header ?? '')?.[1];
  const { GOOGLE_RTDN_AUDIENCE: audience, GOOGLE_RTDN_SERVICE_ACCOUNT_EMAIL: email } = config;
  if (bearer === undefined || audience === undefined || email === undefined) throw new HttpError(401, 'unauthorized');
  try {
    const claims = await verifiers.oidc(bearer, audience);
    if (!claims.emailVerified || claims.email !== email) throw new Error('wrong sender');
  } catch {
    throw new HttpError(401, 'unauthorized');
  }
}

/** `/entitlements`, `/purchases/*` and `/webhooks/*`. Mounted under `/v1`. */
export function billingRouter(config: Config, { verifiers, now = () => new Date() }: BillingDeps): Router {
  const router = Router();
  const service = createBillingService({ config, verifiers, now });
  const purchaseLimit = rateLimit('purchases', 10, 60, (req) => req.userId as string);

  router.get('/entitlements', requireAuth, async (req, res) => {
    res.json(await service.view(req.em, req.userId as string));
  });

  router.post('/entitlements/token', requireAuth, async (req, res) => {
    const { deviceId } = parse(TokenBody, req.body);
    const userId = req.userId as string;
    // Object-level authorisation: only the caller's own, non-revoked device.
    const device = await req.em.findOne(DeviceSchema, { user: userId, deviceId, revokedAt: null });
    if (device === null) throw new HttpError(403, 'device_unknown');
    const view = await service.view(req.em, userId);
    if (!view.premium) throw new HttpError(403, 'not_premium');
    const { token, expiresAt } = await signEntitlementToken(
      config,
      { sub: userId, dev: deviceId, premium: true, source: view.source },
      now(),
      new Date(view.expiresAt as string),
    );
    res.json({ token, expiresAt: expiresAt.toISOString() });
  });

  router.post('/purchases/google', requireAuth, purchaseLimit, async (req, res) => {
    res.json(await service.verifyGoogle(req.em, req.userId as string, parse(GoogleBody, req.body)));
  });

  router.post('/purchases/apple', requireAuth, purchaseLimit, async (req, res) => {
    res.json(await service.verifyApple(req.em, req.userId as string, parse(AppleBody, req.body)));
  });

  router.post('/webhooks/google-rtdn', async (req, res) => {
    await checkPush(config, verifiers, req.header('authorization'));
    await service.googleRtdn(req.em, parse(PushBody, req.body) as { message: { messageId: string; data: string } });
    res.status(204).end();
  });

  router.post('/webhooks/apple', async (req, res) => {
    await service.appleNotification(req.em, parse(AppleHook, req.body).signedPayload);
    res.status(204).end();
  });

  return router;
}

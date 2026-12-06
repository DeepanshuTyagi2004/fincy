import type { RequestHandler } from 'express';
import { verifyAccessToken } from './access-token.js';
import { HttpError } from './errors.js';
import './request-context.js';

const BEARER = /^Bearer (\S+)$/;

/**
 * Verifies our Ed25519 access JWT and sets `req.userId`. Every failure (no
 * header, bad signature, expired, wrong audience, missing key config) gives
 * the same generic 401, so callers learn nothing about why.
 */
export const requireAuth: RequestHandler = async (req, _res, next) => {
  try {
    const token = BEARER.exec(req.header('authorization') ?? '')?.[1];
    if (token === undefined) throw new Error('no token');
    req.userId = await verifyAccessToken(req.app.locals.config, token);
    next();
  } catch {
    next(new HttpError(401, 'unauthorized'));
  }
};

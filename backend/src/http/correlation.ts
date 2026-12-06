import { randomUUID } from 'node:crypto';
import type { RequestHandler } from 'express';
import './request-context.js';

const SAFE_ID = /^[A-Za-z0-9-]{8,64}$/;

/** Assigns a correlation id: reuses a well-formed incoming one, else a new uuid. */
export const correlationId: RequestHandler = (req, res, next) => {
  const incoming = req.header('x-correlation-id');
  req.correlationId = incoming !== undefined && SAFE_ID.test(incoming) ? incoming : randomUUID();
  res.setHeader('X-Correlation-Id', req.correlationId);
  next();
};

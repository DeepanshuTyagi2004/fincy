import type { ErrorRequestHandler, RequestHandler } from 'express';
import './request-context.js';

/** Throw from a handler to send `{ error: code, correlationId, ...extra }`. */
export class HttpError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    readonly extra: Record<string, unknown> = {},
  ) {
    super(code);
  }
}

export const notFound: RequestHandler = (req, res) => {
  res.status(404).json({ error: 'not_found', correlationId: req.correlationId });
};

/**
 * Last middleware in the chain. Express 5 forwards rejected promises here.
 *
 * Never log or return `err.message`: a JSON parse error message contains a
 * fragment of the request body, which can hold financial data. Errors from
 * outside our code only ever map to generic codes.
 */
export const errorHandler: ErrorRequestHandler = (err, req, res, _next) => {
  const { correlationId } = req;
  if (err instanceof HttpError) {
    res.status(err.status).json({ ...err.extra, error: err.code, correlationId });
    return;
  }
  const status = typeof err.status === 'number' && err.status >= 400 && err.status < 600 ? err.status : 500;
  if (status >= 500) {
    // The database error code (SQLSTATE) is safe to log and makes 500s diagnosable; it holds no data.
    const code = typeof err.code === 'string' ? err.code : undefined;
    console.error('unhandled_error', { name: err.name ?? 'unknown', ...(code === undefined ? {} : { code }), correlationId });
    res.status(500).json({ error: 'internal_error', correlationId });
    return;
  }
  res.status(status).json({ error: status === 413 ? 'payload_too_large' : 'bad_request', correlationId });
};

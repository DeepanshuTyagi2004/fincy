import type { ErrorRequestHandler, RequestHandler } from 'express';

export const notFound: RequestHandler = (_req, res) => {
  res.status(404).json({ error: 'not_found' });
};

/**
 * Last middleware in the chain. Express 5 forwards rejected promises here.
 *
 * Never log or return `err.message`: a JSON parse error message contains a
 * fragment of the request body, which can hold financial data.
 */
export const errorHandler: ErrorRequestHandler = (err, _req, res, _next) => {
  const status = typeof err?.status === 'number' && err.status >= 400 && err.status < 600 ? err.status : 500;
  if (status >= 500) {
    console.error('unhandled_error', { name: err?.name ?? 'unknown' });
  }
  res.status(status).json({ error: status >= 500 ? 'internal_error' : 'bad_request' });
};

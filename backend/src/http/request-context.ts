import type { EntityManager } from '@mikro-orm/postgresql';

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      /** Echoed in the `X-Correlation-Id` header and in every error body. */
      correlationId: string;
      /** Request-scoped fork of the ORM entity manager. Set under `/v1`. */
      em: EntityManager;
      /** Set by `requireAuth`. */
      userId?: string;
    }
  }
}

export {};

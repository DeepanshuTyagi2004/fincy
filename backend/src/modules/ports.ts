import type { EntityManager } from '@mikro-orm/postgresql';

/** Implemented by billing; consumed by auth/referral/sync. */
export interface EntitlementPort {
  isPremium(em: EntityManager, userId: string, at: Date): Promise<boolean>;
  grantReferral(em: EntityManager, userId: string, days: number): Promise<void>;
}

/** Default until billing is wired. */
export const noPremium: EntitlementPort = {
  isPremium: async () => false,
  grantReferral: async () => {
    throw new Error('not wired');
  },
};

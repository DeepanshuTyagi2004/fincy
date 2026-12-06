import type { Config } from '../../../config.js';
import type { StoreVerifiers } from '../store.js';
import { createAppleVerifier } from './apple-client.js';
import { verifyGoogleOidc } from './oidc-client.js';
import { createPlayVerifier } from './play-client.js';

/** Real store clients. Nothing connects until the first call, and missing config fails closed. */
export function createStoreVerifiers(config: Config): StoreVerifiers {
  return { play: createPlayVerifier(config), apple: createAppleVerifier(config), oidc: verifyGoogleOidc };
}

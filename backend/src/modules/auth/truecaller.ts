import type { Config } from '../../config.js';
import { HttpError } from '../../http/errors.js';

export interface TruecallerIdentity {
  /** E.164, with leading `+`. */
  phoneNumber: string;
  /** Truecaller `sub`. */
  subject: string;
}

export interface TruecallerVerifier {
  /** Exchanges the OAuth code (PKCE) and reads the verified number. Throws on any failure. */
  verifyCode(input: { authorizationCode: string; codeVerifier: string }): Promise<TruecallerIdentity>;
}

const TOKEN_URL = 'https://oauth-account-noneu.truecaller.com/v1/token';
const USERINFO_URL = 'https://oauth-account-noneu.truecaller.com/v1/userinfo';
const TIMEOUT_MS = 8000;

/** Real verifier over Truecaller's OAuth token and userinfo endpoints. `fetchFn` is for tests. */
export function createTruecallerVerifier(
  config: Pick<Config, 'TRUECALLER_CLIENT_ID'>,
  fetchFn: typeof fetch = fetch,
): TruecallerVerifier {
  const clientId = config.TRUECALLER_CLIENT_ID;
  if (clientId === undefined) {
    return {
      verifyCode: async () => {
        throw new HttpError(503, 'provider_unavailable');
      },
    };
  }
  return {
    async verifyCode({ authorizationCode, codeVerifier }) {
      // Network failure and 5xx are an outage (503); other non-2xx answers mean a bad code (plain error, 401).
      const call: typeof fetch = async (url, init) => {
        let res;
        try {
          res = await fetchFn(url, init);
        } catch {
          throw new HttpError(503, 'provider_unavailable');
        }
        if (res.status >= 500) throw new HttpError(503, 'provider_unavailable');
        return res;
      };
      const tokenRes = await call(TOKEN_URL, {
        method: 'POST',
        headers: { 'content-type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({
          grant_type: 'authorization_code',
          client_id: clientId,
          code: authorizationCode,
          code_verifier: codeVerifier,
        }),
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
      if (!tokenRes.ok) throw new Error('token_exchange_failed');
      const { access_token: accessToken } = (await tokenRes.json()) as { access_token?: string };
      if (typeof accessToken !== 'string') throw new Error('no_access_token');

      const infoRes = await call(USERINFO_URL, {
        headers: { authorization: `Bearer ${accessToken}` },
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
      if (!infoRes.ok) throw new Error('userinfo_failed');
      const info = (await infoRes.json()) as { sub?: string; phone_number?: string };
      const digits = typeof info.phone_number === 'string' ? info.phone_number.replace(/\D/g, '') : '';
      if (typeof info.sub !== 'string' || digits.length < 8) throw new Error('no_phone');
      return { phoneNumber: `+${digits}`, subject: info.sub };
    },
  };
}

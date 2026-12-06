import { describe, expect, it } from 'vitest';
import { createTruecallerVerifier } from '../../../src/modules/auth/truecaller.js';

const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status });
const input = { authorizationCode: 'code-1', codeVerifier: 'ver-1' };

function fakeFetch(token: Response, info?: Response) {
  const calls: { url: string; init: RequestInit | undefined }[] = [];
  const f = (async (url: string, init?: RequestInit) => {
    calls.push({ url, init });
    return calls.length === 1 ? token : (info as Response);
  }) as unknown as typeof fetch;
  return { f, calls };
}

describe('createTruecallerVerifier', () => {
  it('exchanges the code (PKCE) then reads userinfo (recorded response shapes)', async () => {
    const { f, calls } = fakeFetch(
      json(200, { access_token: 'AT', expires_in: 3600, token_type: 'Bearer' }),
      json(200, { sub: 'tc-sub', phone_number: '919876543210', phone_number_country_code: 'IN', given_name: 'A' }),
    );
    const out = await createTruecallerVerifier({ TRUECALLER_CLIENT_ID: 'cid' }, f).verifyCode(input);
    expect(out).toEqual({ phoneNumber: '+919876543210', subject: 'tc-sub' });
    expect(calls[0]!.url).toBe('https://oauth-account-noneu.truecaller.com/v1/token');
    const form = (calls[0]!.init!.body as URLSearchParams).toString();
    expect(form).toBe('grant_type=authorization_code&client_id=cid&code=code-1&code_verifier=ver-1');
    expect(calls[1]!.url).toBe('https://oauth-account-noneu.truecaller.com/v1/userinfo');
    expect((calls[1]!.init!.headers as Record<string, string>).authorization).toBe('Bearer AT');
  });

  it.each([
    ['token endpoint error', json(400, { error: 'invalid_grant' }), undefined],
    ['no access token', json(200, {}), undefined],
    ['userinfo error', json(200, { access_token: 'AT' }), json(401, {})],
    ['no phone', json(200, { access_token: 'AT' }), json(200, { sub: 's' })],
    ['no sub', json(200, { access_token: 'AT' }), json(200, { phone_number: '919876543210' })],
  ])('throws on %s', async (_n, token, info) => {
    const { f } = fakeFetch(token, info);
    await expect(createTruecallerVerifier({ TRUECALLER_CLIENT_ID: 'cid' }, f).verifyCode(input)).rejects.toThrow();
  });

  it('maps outages (network error, 5xx) to 503', async () => {
    const v = (f: typeof fetch) => createTruecallerVerifier({ TRUECALLER_CLIENT_ID: 'cid' }, f).verifyCode(input);
    await expect(v((async () => Promise.reject(new Error('net'))) as never)).rejects.toMatchObject({ status: 503 });
    await expect(v(fakeFetch(json(502, {})).f)).rejects.toMatchObject({ status: 503 });
    await expect(v(fakeFetch(json(200, { access_token: 'AT' }), json(500, {})).f)).rejects.toMatchObject({ status: 503 });
  });

  it('uses global fetch by default and 503s when unconfigured', async () => {
    expect(createTruecallerVerifier({ TRUECALLER_CLIENT_ID: 'cid' })).toBeDefined();
    await expect(createTruecallerVerifier({ TRUECALLER_CLIENT_ID: undefined }).verifyCode(input)).rejects.toMatchObject({
      status: 503,
    });
  });
});

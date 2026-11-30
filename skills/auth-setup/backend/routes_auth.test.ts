// Route-level tests for the scaffolded auth routes.
// ADAPT: update the import path below once merged into your project's
// test/ directory — this file assumes it lives at the same depth as
// testing-setup's test/helpers/db.ts (e.g. test/routes/auth.test.ts).
import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { SELF, env } from 'cloudflare:test';
import { truncateAll, BASE_URL } from '../helpers/db';
import { createUserWithSession } from '../helpers/fixtures_auth';
import { generateState, verifyState, exchangeCode } from '../../src/utils/oauth';
import { handleMicrosoftAuth, handleMicrosoftCallback } from '../../src/routes/auth';
import { COOKIE, OAUTH, STATE_EXPIRY_MS } from '../../src/constants';

// ADAPT: use a provider you kept (rename the handleMicrosoft* imports too);
// the PKCE assertions need one with pkce: true — drop them if none.
const PROVIDER = 'microsoft';
const CALLBACK_URL = `${BASE_URL}/auth/${PROVIDER}/callback`;

function callbackRequest(state: string, cookie?: string): Request {
  const url = `${CALLBACK_URL}?code=test-code&state=${encodeURIComponent(state)}`;
  return new Request(url, { headers: cookie ? { Cookie: cookie } : {} });
}

/** Stub outbound fetch so no real provider is called; token endpoint answers 400. */
function stubFetch() {
  return vi.spyOn(globalThis, 'fetch').mockResolvedValue(new Response('{}', { status: 400 }));
}

/** All Set-Cookie values. Headers.get joins them with ", "; none of ours contain commas.
 *  (Avoids Headers.getSetCookie, which older workers-types entrypoints lack.) */
function setCookies(res: Response): string[] {
  return (res.headers.get('Set-Cookie') ?? '').split(/, (?=[\w-]+=)/);
}

function tokenCalls(spy: ReturnType<typeof stubFetch>) {
  return spy.mock.calls.filter(([url]) => String(url) === OAUTH[PROVIDER].tokenUrl);
}

describe('GET /api/me', () => {
  beforeEach(async () => {
    await truncateAll();
  });

  it('returns 200 with the expected user fields for a valid session', async () => {
    const user = await createUserWithSession(env);

    const res = await SELF.fetch(`${BASE_URL}/api/me`, {
      headers: { Cookie: user.cookie },
    });

    expect(res.status).toBe(200);
    const body = (await res.json()) as { id: string; email: string };
    expect(body.id).toBe(user.id);
    expect(body.email).toBe(user.email);
  });

  it('returns 401 when no session cookie is present', async () => {
    const res = await SELF.fetch(`${BASE_URL}/api/me`);
    expect(res.status).toBe(401);
  });
});

describe('GET /auth/:provider/callback', () => {
  beforeEach(async () => {
    await truncateAll();
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('rejects a tampered state parameter with 400', async () => {
    const { state, nonce } = await generateState(env);
    const tampered = `${state}tampered`;

    const res = await SELF.fetch(
      `${CALLBACK_URL}?code=test-code&state=${encodeURIComponent(tampered)}`,
      { headers: { Cookie: `${COOKIE.OAUTH_STATE}=${nonce}` } }
    );

    expect(res.status).toBe(400);
    expect(await res.text()).toBe('Invalid callback');
  });

  it('rejects a valid signed state with no oauth_state cookie, without exchanging the code', async () => {
    const fetchSpy = stubFetch();
    const { state } = await generateState(env);

    const res = await handleMicrosoftCallback(callbackRequest(state), env);

    expect(res.status).toBe(400);
    expect(await res.text()).toBe('Invalid callback');
    expect(tokenCalls(fetchSpy)).toHaveLength(0);
  });

  it('rejects a state whose nonce differs from the oauth_state cookie', async () => {
    const fetchSpy = stubFetch();
    const { state } = await generateState(env);
    const { nonce: otherNonce } = await generateState(env);

    const res = await handleMicrosoftCallback(
      callbackRequest(state, `${COOKIE.OAUTH_STATE}=${otherNonce}`), env
    );

    expect(res.status).toBe(400);
    expect(tokenCalls(fetchSpy)).toHaveLength(0);
  });

  it('rejects a state older than STATE_EXPIRY_MS', async () => {
    const fetchSpy = stubFetch();
    const now = Date.now();
    const clock = vi.spyOn(Date, 'now').mockReturnValue(now - STATE_EXPIRY_MS - 1000);
    const { state, nonce } = await generateState(env);
    clock.mockRestore();

    const res = await handleMicrosoftCallback(
      callbackRequest(state, `${COOKIE.OAUTH_STATE}=${nonce}`), env
    );

    expect(res.status).toBe(400);
    expect(tokenCalls(fetchSpy)).toHaveLength(0);
  });

  it('passes the state gate with a matching cookie and sends the PKCE verifier', async () => {
    const fetchSpy = stubFetch();
    const { state, nonce } = await generateState(env);
    const verifier = 'v'.repeat(43);

    const res = await handleMicrosoftCallback(
      callbackRequest(state, `${COOKIE.OAUTH_STATE}=${nonce}; ${COOKIE.OAUTH_PKCE}=${verifier}`),
      env
    );

    // Stubbed token endpoint answers 400 → exchange fails → 502, not the 400 state gate.
    expect(res.status).toBe(502);
    const calls = tokenCalls(fetchSpy);
    expect(calls).toHaveLength(1);
    const body = new URLSearchParams(String(calls[0][1]?.body));
    expect(body.get('code_verifier')).toBe(verifier);
  });

  it('clears both flow cookies on every callback outcome', async () => {
    const { state } = await generateState(env);

    const res = await handleMicrosoftCallback(callbackRequest(state), env);

    const setCookie = setCookies(res);
    expect(setCookie).toContain(
      `${COOKIE.OAUTH_STATE}=; HttpOnly; Secure; SameSite=Lax; Max-Age=0; Path=/`
    );
    expect(setCookie).toContain(
      `${COOKIE.OAUTH_PKCE}=; HttpOnly; Secure; SameSite=Lax; Max-Age=0; Path=/`
    );
  });
});

describe('GET /auth/:provider (init)', () => {
  it('sets the oauth_state cookie and signs ts.nonce in the state param', async () => {
    const res = await handleMicrosoftAuth(new Request(`${BASE_URL}/auth/${PROVIDER}`), env);

    expect(res.status).toBe(302);
    const setCookie = setCookies(res);
    const stateCookie = setCookie.find((c) => c.startsWith(`${COOKIE.OAUTH_STATE}=`));
    expect(stateCookie).toMatch(/; HttpOnly; Secure; SameSite=Lax; Max-Age=600; Path=\/$/);
    const nonce = stateCookie!.split(';')[0].split('=')[1];

    const location = new URL(res.headers.get('Location')!);
    const state = location.searchParams.get('state')!;
    expect(state.split('.')[1]).toBe(nonce);
    expect(await verifyState(state, nonce, env)).toBe(true);
  });

  it('sends an S256 code_challenge for a PKCE-enabled provider', async () => {
    const res = await handleMicrosoftAuth(new Request(`${BASE_URL}/auth/${PROVIDER}`), env);

    const location = new URL(res.headers.get('Location')!);
    expect(location.searchParams.get('code_challenge_method')).toBe('S256');
    const pkceCookie = setCookies(res).find((c) => c.startsWith(`${COOKIE.OAUTH_PKCE}=`));
    const verifier = pkceCookie!.split(';')[0].split('=')[1];
    expect(verifier.length).toBeGreaterThanOrEqual(43);
    const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier));
    const expected = btoa(String.fromCharCode(...new Uint8Array(digest)))
      .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    expect(location.searchParams.get('code_challenge')).toBe(expected);
  });
});

describe('generateState / verifyState', () => {
  it('round-trips with the matching nonce and rejects a missing or wrong one', async () => {
    const { state, nonce } = await generateState(env);

    expect(nonce).toMatch(/^[0-9a-f]{32,}$/);
    expect(await verifyState(state, nonce, env)).toBe(true);
    expect(await verifyState(state, undefined, env)).toBe(false);
    expect(await verifyState(state, nonce.replace(/.$/, (c) => (c === '0' ? '1' : '0')), env)).toBe(false);
  });
});

describe('exchangeCode', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('sends code_verifier in the token request body when given', async () => {
    const fetchSpy = vi.spyOn(globalThis, 'fetch').mockResolvedValue(
      Response.json({ access_token: 'at-1' })
    );

    const tokens = await exchangeCode({
      tokenUrl: 'https://provider.test/token',
      code: 'c-1',
      clientId: 'id-1',
      clientSecret: 'secret-1',
      redirectUri: 'https://app.test/cb',
      codeVerifier: 'verifier-1',
    });

    expect(tokens.access_token).toBe('at-1');
    const body = new URLSearchParams(String(fetchSpy.mock.calls[0][1]?.body));
    expect(body.get('code_verifier')).toBe('verifier-1');
    expect(body.get('client_secret')).toBe('secret-1');
  });
});

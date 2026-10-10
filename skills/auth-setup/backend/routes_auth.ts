// OAuth routes for LinkedIn, Google, and Microsoft.
// ADAPT: delete the entire section for any provider you are NOT using.
// ADAPT: update USER_COLS to match your actual users table columns.
// ADAPT: update PROVIDER_ID_FIELD to include only the providers you are using.
// ADAPT: if not storing linkedin_access_token, remove it from upsertUser.

import { createDbClient } from '../db/client';
import { Env, User } from '../types';
import {
  generateState,
  checkState,
  generatePkce,
  exchangeCode,
  fetchUserProfile,
  storeSession,
  deleteSession,
} from '../utils/oauth';
import { parseCookies } from '../middleware/auth';
import { COOKIE, COOKIE_MAX_AGE, OAUTH } from '../constants';
import { createLogger, requestLogger } from '../logger';

const logger = createLogger('auth');

function safeDecodeURIComponent(value: string): string | null {
  try { return decodeURIComponent(value); } catch { return null; }
}

function validateAppUrl(url: string): string {
  const parsed = new URL(url);
  const isLocal = parsed.hostname === 'localhost' || parsed.hostname === '127.0.0.1';
  if (parsed.protocol !== 'https:' && !(isLocal && parsed.protocol === 'http:')) {
    throw new Error(`APP_URL must use https (or http on localhost), got: ${parsed.protocol}`);
  }
  return parsed.origin;
}

// ADAPT: list only the columns that exist in your users table
const USER_COLS = `id, linkedin_id, google_id, microsoft_id,
                   email, name, profile_url, linkedin_access_token,
                   created_at, updated_at, is_admin`;

// ADAPT: remove entries for providers you are not using
const PROVIDER_ID_FIELD = {
  linkedin:  'linkedin_id',
  google:    'google_id',
  microsoft: 'microsoft_id',
} as const satisfies Record<string, string>;

type Provider = keyof typeof PROVIDER_ID_FIELD;

// ---------------------------------------------------------------------------
// Provider credential lookups — ADAPT: delete unused providers
// ---------------------------------------------------------------------------

function getClientId(env: Env, provider: Provider): string {
  const map: Record<Provider, string | undefined> = {
    linkedin:  env.LINKEDIN_CLIENT_ID,
    google:    env.GOOGLE_CLIENT_ID,
    microsoft: env.MICROSOFT_CLIENT_ID,
  };
  return map[provider] ?? '';
}

function getClientSecret(env: Env, provider: Provider): string {
  const map: Record<Provider, string | undefined> = {
    linkedin:  env.LINKEDIN_CLIENT_SECRET,
    google:    env.GOOGLE_CLIENT_SECRET,
    microsoft: env.MICROSOFT_CLIENT_SECRET,
  };
  return map[provider] ?? '';
}

// ---------------------------------------------------------------------------
// upsertUser — shared across all providers
// 1. Fast path: existing provider link
// 2. Email match: link new provider to existing account
// 3. New user: insert
// ---------------------------------------------------------------------------

async function upsertUser(
  env: Env,
  profile: {
    provider: Provider;
    provider_id: string;
    email: string;
    name?: string;
    picture?: string;
    linkedin_access_token?: string; // ADAPT: remove if not storing LinkedIn tokens
  }
): Promise<{ user: User; isNew: boolean }> {
  const email = profile.email.trim().toLowerCase();
  const name = (profile.name ?? profile.email.split('@')[0]).trim();
  const idField = PROVIDER_ID_FIELD[profile.provider];
  const db = await createDbClient(env);
  try {
    const { rows: byProvider } = await db.query<User>(
      `SELECT ${USER_COLS} FROM users WHERE ${idField} = $1`,
      [profile.provider_id]
    );
    if (byProvider.length > 0) {
      const { rows } = await db.query<User>(
        `UPDATE users
         SET email = $2, name = $3, profile_url = $4,
             linkedin_access_token = COALESCE($5, linkedin_access_token),
             updated_at = NOW()
         WHERE id = $1
         RETURNING ${USER_COLS}`,
        [byProvider[0].id, email, name, profile.picture ?? null, profile.linkedin_access_token ?? null]
      );
      return { user: rows[0], isNew: false };
    }

    const { rows: byEmail } = await db.query<User>(
      `SELECT ${USER_COLS} FROM users WHERE lower(email) = $1`,
      [email]
    );
    if (byEmail.length > 0) {
      const { rows } = await db.query<User>(
        `UPDATE users
         SET ${idField} = $2, name = $3, profile_url = $4,
             linkedin_access_token = COALESCE($5, linkedin_access_token),
             updated_at = NOW()
         WHERE id = $1
         RETURNING ${USER_COLS}`,
        [byEmail[0].id, profile.provider_id, name, profile.picture ?? null, profile.linkedin_access_token ?? null]
      );
      return { user: rows[0], isNew: false };
    }

    const { rows } = await db.query<User>(
      `INSERT INTO users (${idField}, email, name, profile_url, linkedin_access_token)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING ${USER_COLS}`,
      [profile.provider_id, email, name, profile.picture ?? null, profile.linkedin_access_token ?? null]
    );
    return { user: rows[0], isNew: true };
  } finally {
    await db.end();
  }
}

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

function safeReturnTo(value: string | null | undefined): string {
  if (!value) return '/dashboard'; // ADAPT: update default post-login path
  if (!value.startsWith('/') || value.startsWith('//')) return '/dashboard';
  return value;
}

/** Short-lived OAuth flow cookie (state nonce / PKCE verifier). Lax: the provider
 *  returns via a top-level GET, which Strict would strip the cookie from. */
function flowCookie(name: string, value: string, maxAge: number): string {
  return `${name}=${value}; HttpOnly; Secure; SameSite=Lax; Max-Age=${maxAge}; Path=/`;
}

function authInitResponse(authUrl: URL, returnTo: string | null, flowCookies: string[]): Response {
  const headers = new Headers({ Location: authUrl.toString() });
  for (const cookie of flowCookies) headers.append('Set-Cookie', cookie);
  if (returnTo) {
    const safe = safeReturnTo(returnTo);
    if (safe !== '/dashboard') {
      headers.append(
        'Set-Cookie',
        `${COOKIE.RETURN_TO}=${encodeURIComponent(safe)}; HttpOnly; Secure; SameSite=Lax; Max-Age=${COOKIE_MAX_AGE.RETURN_TO}; Path=/`
      );
    }
  }
  return new Response(null, { status: 302, headers });
}

async function createSessionAndRedirect(request: Request, env: Env, user: User): Promise<Response> {
  const token = crypto.randomUUID();
  await storeSession(env, token, user.id);
  const cookies = parseCookies(request.headers.get('Cookie') || '');
  const returnToRaw = cookies[COOKIE.RETURN_TO]
    ? safeDecodeURIComponent(cookies[COOKIE.RETURN_TO])
    : null;
  const location = safeReturnTo(returnToRaw);
  const headers = new Headers({
    Location: location,
    'Set-Cookie': `${COOKIE.SESSION}=${token}; HttpOnly; Secure; SameSite=Lax; Max-Age=${COOKIE_MAX_AGE.SESSION}; Path=/`,
  });
  if (returnToRaw) {
    headers.append(
      'Set-Cookie',
      `${COOKIE.RETURN_TO}=; HttpOnly; SameSite=Lax; Max-Age=${COOKIE_MAX_AGE.CLEAR}; Path=/`
    );
  }
  return new Response(null, { status: 302, headers });
}

function getCallbackParams(request: Request): { code: string | null; state: string | null } {
  const url = new URL(request.url);
  return { code: url.searchParams.get('code'), state: url.searchParams.get('state') };
}

// ---------------------------------------------------------------------------
// Generic OAuth init — builds the authorization URL for any provider
// ---------------------------------------------------------------------------

async function handleOAuthInit(
  request: Request,
  env: Env,
  provider: Provider
): Promise<Response> {
  const returnTo = new URL(request.url).searchParams.get('returnTo');
  const { state, nonce } = await generateState(env);
  const authUrl = new URL(OAUTH[provider].authUrl);
  authUrl.searchParams.set('response_type', 'code');
  authUrl.searchParams.set('client_id', getClientId(env, provider));
  authUrl.searchParams.set('redirect_uri', `${validateAppUrl(env.APP_URL)}/auth/${provider}/callback`);
  authUrl.searchParams.set('scope', OAUTH[provider].scope);
  authUrl.searchParams.set('state', state);
  const cookies = [flowCookie(COOKIE.OAUTH_STATE, nonce, COOKIE_MAX_AGE.OAUTH_STATE)];
  if (OAUTH[provider].pkce) {
    const { verifier, challenge } = await generatePkce();
    authUrl.searchParams.set('code_challenge', challenge);
    authUrl.searchParams.set('code_challenge_method', 'S256');
    cookies.push(flowCookie(COOKIE.OAUTH_PKCE, verifier, COOKIE_MAX_AGE.OAUTH_PKCE));
  }
  return authInitResponse(authUrl, returnTo, cookies);
}

// ---------------------------------------------------------------------------
// Generic OAuth callback — exchanges code, upserts user, creates session
// ---------------------------------------------------------------------------

async function completeOAuthLogin(
  request: Request,
  env: Env,
  provider: Provider,
  code: string
): Promise<Response> {
  const cookies = parseCookies(request.headers.get('Cookie') || '');
  const tokens = await exchangeCode({
    tokenUrl: OAUTH[provider].tokenUrl,
    code,
    clientId: getClientId(env, provider),
    clientSecret: getClientSecret(env, provider),
    redirectUri: `${validateAppUrl(env.APP_URL)}/auth/${provider}/callback`,
    codeVerifier: OAUTH[provider].pkce ? cookies[COOKIE.OAUTH_PKCE] : undefined,
  });
  const profile = await fetchUserProfile(OAUTH[provider].userInfoUrl, tokens.access_token);
  const { user } = await upsertUser(env, {
    provider,
    provider_id: profile.sub,
    email: profile.email,
    name: profile.name?.trim(),
    picture: profile.picture,
    // ADAPT: remove linkedin_access_token if not posting to LinkedIn
    linkedin_access_token: provider === 'linkedin' ? tokens.access_token : undefined,
  });
  return createSessionAndRedirect(request, env, user);
}

/** Single-use flow cookies: cleared on every callback outcome. */
function clearFlowCookies(res: Response): Response {
  res.headers.append('Set-Cookie', flowCookie(COOKIE.OAUTH_STATE, '', COOKIE_MAX_AGE.CLEAR));
  res.headers.append('Set-Cookie', flowCookie(COOKIE.OAUTH_PKCE, '', COOKIE_MAX_AGE.CLEAR));
  return res;
}

/** True when state is signed, unexpired, and bound to this browser's oauth_state cookie. */
async function stateGatePasses(request: Request, env: Env, provider: Provider, state: string): Promise<boolean> {
  const cookies = parseCookies(request.headers.get('Cookie') || '');
  const result = await checkState(state, cookies[COOKIE.OAUTH_STATE], env);
  if (result === 'ok') return true;
  // Never log the state or nonce values.
  const log = requestLogger(logger, request);
  log.warn('oauth state rejected', {
    provider,
    reason: result,
  });
  return false;
}

async function handleOAuthCallback(
  request: Request,
  env: Env,
  provider: Provider
): Promise<Response> {
  const { code, state } = getCallbackParams(request);
  if (!code || !state || !(await stateGatePasses(request, env, provider, state))) {
    return clearFlowCookies(new Response('Invalid callback', { status: 400 }));
  }
  try {
    return clearFlowCookies(await completeOAuthLogin(request, env, provider, code));
  } catch (err) {
    requestLogger(logger, request).error('oauth callback failed', {
      provider,
      err: err instanceof Error ? err.message : String(err),
    });
    return clearFlowCookies(new Response('Authentication failed', { status: 502 }));
  }
}

// ---------------------------------------------------------------------------
// Exported handlers — thin wrappers around the generic functions
// ADAPT: delete handlers for providers you are not using
// ---------------------------------------------------------------------------

export function handleLinkedInAuth(request: Request, env: Env): Promise<Response> {
  return handleOAuthInit(request, env, 'linkedin');
}

export function handleLinkedInCallback(request: Request, env: Env, ctx?: ExecutionContext): Promise<Response> {
  return handleOAuthCallback(request, env, 'linkedin');
}

export function handleGoogleAuth(request: Request, env: Env): Promise<Response> {
  return handleOAuthInit(request, env, 'google');
}

export function handleGoogleCallback(request: Request, env: Env, ctx?: ExecutionContext): Promise<Response> {
  return handleOAuthCallback(request, env, 'google');
}

export function handleMicrosoftAuth(request: Request, env: Env): Promise<Response> {
  return handleOAuthInit(request, env, 'microsoft');
}

export function handleMicrosoftCallback(request: Request, env: Env, ctx?: ExecutionContext): Promise<Response> {
  return handleOAuthCallback(request, env, 'microsoft');
}

// ---------------------------------------------------------------------------
// Logout
// ---------------------------------------------------------------------------

export async function handleLogout(request: Request, env: Env): Promise<Response> {
  const cookies = parseCookies(request.headers.get('Cookie') || '');
  if (cookies[COOKIE.SESSION]) {
    await deleteSession(env, cookies[COOKIE.SESSION]);
  }
  return new Response(null, {
    status: 302,
    headers: {
      Location: '/',
      'Set-Cookie': `${COOKIE.SESSION}=; HttpOnly; Secure; SameSite=Lax; Max-Age=${COOKIE_MAX_AGE.CLEAR}; Path=/`,
    },
  });
}

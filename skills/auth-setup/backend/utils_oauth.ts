import { Env } from '../types';
import { STATE_EXPIRY_MS, SESSION_TTL_SECONDS, SESSION_INDEX_PREFIX } from '../constants';

// ---------------------------------------------------------------------------
// OAuth state signing + browser binding
// State = "<timestamp_ms>.<nonce_hex>.<hex_hmac(ts.nonce)>" — no KV needed:
// the HMAC proves we issued it, and the same nonce in the HttpOnly
// oauth_state cookie proves this browser started the flow (login-CSRF guard).
// ---------------------------------------------------------------------------

const NONCE_BYTES = 16;
const PKCE_VERIFIER_BYTES = 32; // RFC 7636 §4.1: 32 octets → 43-char base64url

/** Cache imported CryptoKey per APP_SECRET value to avoid re-importing on every call. */
let cachedSecret: string | null = null;
let cachedKey: CryptoKey | null = null;

async function getHmacKey(secret: string): Promise<CryptoKey> {
  if (cachedKey && cachedSecret === secret) return cachedKey;
  const enc = new TextEncoder();
  cachedKey = await crypto.subtle.importKey(
    'raw',
    enc.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign']
  );
  cachedSecret = secret;
  return cachedKey;
}

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes).map((b) => b.toString(16).padStart(2, '0')).join('');
}

function toBase64Url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes))
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
}

function randomBytes(n: number): Uint8Array {
  return crypto.getRandomValues(new Uint8Array(n));
}

async function hmacHex(message: string, secret: string): Promise<string> {
  const key = await getHmacKey(secret);
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(message));
  return toHex(new Uint8Array(sig));
}

/** Constant-time string comparison (length is not secret). */
function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

export async function generateState(env: Env): Promise<{ state: string; nonce: string }> {
  const ts = Date.now().toString();
  const nonce = toHex(randomBytes(NONCE_BYTES));
  const mac = await hmacHex(`${ts}.${nonce}`, env.APP_SECRET);
  return { state: `${ts}.${nonce}.${mac}`, nonce };
}

export type StateCheck = 'ok' | 'missing_cookie' | 'expired' | 'bad_mac' | 'nonce_mismatch';

/** Like verifyState, but says why a state was rejected (for logging — never log the values). */
export async function checkState(
  state: string,
  nonceFromCookie: string | undefined,
  env: Env
): Promise<StateCheck> {
  if (!nonceFromCookie) return 'missing_cookie';
  const parts = state.split('.');
  if (parts.length !== 3) return 'bad_mac';
  const [ts, nonce, mac] = parts;
  const age = Date.now() - parseInt(ts, 10);
  if (!(age >= 0 && age <= STATE_EXPIRY_MS)) return 'expired';
  const expected = await hmacHex(`${ts}.${nonce}`, env.APP_SECRET);
  if (!timingSafeEqual(expected, mac)) return 'bad_mac';
  if (!timingSafeEqual(nonce, nonceFromCookie)) return 'nonce_mismatch';
  return 'ok';
}

export async function verifyState(
  state: string,
  nonceFromCookie: string | undefined,
  env: Env
): Promise<boolean> {
  return (await checkState(state, nonceFromCookie, env)) === 'ok';
}

/** PKCE (RFC 7636): random verifier + S256 challenge = base64url(SHA-256(verifier)). */
export async function generatePkce(): Promise<{ verifier: string; challenge: string }> {
  const verifier = toBase64Url(randomBytes(PKCE_VERIFIER_BYTES));
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier));
  return { verifier, challenge: toBase64Url(new Uint8Array(digest)) };
}

// ---------------------------------------------------------------------------
// Token exchange + profile fetch (standard OIDC / OAuth2 code flow)
// ---------------------------------------------------------------------------

export async function exchangeCode(opts: {
  tokenUrl: string;
  code: string;
  clientId: string;
  clientSecret: string;
  redirectUri: string;
  codeVerifier?: string; // PKCE — present only for providers with pkce: true
}): Promise<{ access_token: string; [key: string]: unknown }> {
  const body = new URLSearchParams({
    grant_type: 'authorization_code',
    code: opts.code,
    client_id: opts.clientId,
    client_secret: opts.clientSecret,
    redirect_uri: opts.redirectUri,
  });
  if (opts.codeVerifier) body.set('code_verifier', opts.codeVerifier);
  const res = await fetch(opts.tokenUrl, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body,
    signal: AbortSignal.timeout(5000),
  });
  if (!res.ok) {
    const category = res.status < 500 ? 'client' : 'provider';
    throw new Error(`Token exchange failed (${category} error ${res.status})`);
  }
  let data: Record<string, unknown>;
  try {
    data = (await res.json()) as Record<string, unknown>;
  } catch {
    throw new Error('Token exchange response was not valid JSON');
  }
  if (typeof data.access_token !== 'string') {
    throw new Error('Token exchange response missing access_token');
  }
  return data as { access_token: string; [key: string]: unknown };
}

export async function fetchUserProfile(
  url: string,
  accessToken: string
): Promise<{ sub: string; email: string; name: string; picture?: string }> {
  const res = await fetch(url, {
    headers: { Authorization: `Bearer ${accessToken}` },
    signal: AbortSignal.timeout(5000),
  });
  if (!res.ok) {
    const category = res.status < 500 ? 'client' : 'provider';
    throw new Error(`Profile fetch failed (${category} error ${res.status})`);
  }
  let data: Record<string, unknown>;
  try {
    data = (await res.json()) as Record<string, unknown>;
  } catch {
    throw new Error('Profile response was not valid JSON');
  }
  if (typeof data.sub !== 'string' || typeof data.email !== 'string') {
    throw new Error('Profile response missing required fields (sub, email)');
  }
  return {
    sub: data.sub,
    email: data.email,
    name: typeof data.name === 'string' ? data.name : '',
    picture: typeof data.picture === 'string' ? data.picture : undefined,
  };
}

// ---------------------------------------------------------------------------
// Session helpers — KV-backed, TTL from shared constant
// Requires: SESSION_STORE KVNamespace binding in wrangler.toml
// ---------------------------------------------------------------------------

export async function storeSession(env: Env, token: string, userId: string): Promise<void> {
  await env.SESSION_STORE.put(token, userId, { expirationTtl: SESSION_TTL_SECONDS });
  // Index entry so all of a user's sessions are enumerable (see revokeAllSessions).
  await env.SESSION_STORE.put(`${SESSION_INDEX_PREFIX}${userId}:${token}`, '1', {
    expirationTtl: SESSION_TTL_SECONDS,
  });
}

export async function getSessionUserId(env: Env, token: string): Promise<string | null> {
  return env.SESSION_STORE.get(token);
}

export async function deleteSession(env: Env, token: string): Promise<void> {
  await env.SESSION_STORE.delete(token);
}

/**
 * Revoke every session for a user (used by compliance-setup's
 * handleDeleteAccount — see backend/routes_me.ts).
 * Interface contract: Env -> userId -> void; safe to call when the
 * user has zero sessions.
 */
export async function revokeAllSessions(env: Env, userId: string): Promise<void> {
  const prefix = `${SESSION_INDEX_PREFIX}${userId}:`;
  let cursor: string | undefined;
  do {
    const list = await env.SESSION_STORE.list({ prefix, cursor });
    await Promise.all(list.keys.map(async (k) => {
      const token = k.name.slice(prefix.length);
      await env.SESSION_STORE.delete(token);
      await env.SESSION_STORE.delete(k.name);
    }));
    cursor = list.list_complete ? undefined : list.cursor;
  } while (cursor);
}

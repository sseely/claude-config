// Auth-related constants — merge into your project's src/constants.ts.
// ADAPT: remove OAUTH entries for providers you are not using.
// ADAPT: adjust LinkedIn scope — remove w_member_social if not posting to LinkedIn.

export const COOKIE = {
  SESSION:  'session',   // ADAPT: rename if your project uses a different cookie name
  RETURN_TO: 'return_to',
  OAUTH_STATE: 'oauth_state', // nonce that binds the signed state to this browser
  OAUTH_PKCE:  'oauth_pkce',  // PKCE code_verifier (never placed in state)
} as const;

/** OAuth state token validity window — also the lifetime of the flow cookies */
export const STATE_EXPIRY_MS = 10 * 60 * 1000; // 10 minutes

/** Max-age values in seconds */
export const COOKIE_MAX_AGE = {
  SESSION:   30 * 24 * 60 * 60, // 30 days
  RETURN_TO: 10 * 60,            // 10 minutes
  OAUTH_STATE: STATE_EXPIRY_MS / 1000,
  OAUTH_PKCE:  STATE_EXPIRY_MS / 1000,
  CLEAR:     0,
} as const;

/** Session TTL in seconds — used by both KV storage and cookie Max-Age */
export const SESSION_TTL_SECONDS = 30 * 24 * 60 * 60; // 30 days

/** KV key prefix for the per-user session index (see revokeAllSessions) */
export const SESSION_INDEX_PREFIX = 'by-user:';

// pkce: send an S256 code_challenge + code_verifier. Enable only where the
// provider's web-server (confidential client) docs document PKCE — re-check in
// Step 1b. As verified 2026-10-09: Microsoft documents it for confidential
// clients; Google's web-server guide and LinkedIn's 3-legged flow do not.
export const OAUTH = {
  // ADAPT: delete providers you are not using
  linkedin: {
    authUrl:     'https://www.linkedin.com/oauth/v2/authorization',
    tokenUrl:    'https://www.linkedin.com/oauth/v2/accessToken',
    userInfoUrl: 'https://api.linkedin.com/v2/userinfo',
    // Remove w_member_social if you don't need LinkedIn API posting
    scope:       'openid profile email w_member_social',
    pkce:        false,
  },
  google: {
    authUrl:     'https://accounts.google.com/o/oauth2/v2/auth',
    tokenUrl:    'https://oauth2.googleapis.com/token',
    userInfoUrl: 'https://openidconnect.googleapis.com/v1/userinfo',
    scope:       'openid profile email',
    pkce:        false,
  },
  microsoft: {
    authUrl:     'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
    tokenUrl:    'https://login.microsoftonline.com/common/oauth2/v2.0/token',
    userInfoUrl: 'https://graph.microsoft.com/oidc/userinfo',
    scope:       'openid profile email',
    pkce:        true,
  },
} as const;

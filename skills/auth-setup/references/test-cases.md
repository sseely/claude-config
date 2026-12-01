# auth-setup — Required test cases

Moved from `SKILL.md` Step 14b. The tests written from
`backend/routes_auth.test.ts` and `backend/middleware_auth.test.ts` must
cover, at minimum:

- **Happy path**: `GET /api/me` with a valid session cookie — assert 200 and
  the expected user fields.
- **401**: `GET /api/me` with no session cookie — assert 401.
- **Tampered OAuth state**: `GET /auth/<provider>/callback` with a tampered
  `state` query param — assert 400 `Invalid callback`.
- **State binding**: a valid signed state with no `oauth_state` cookie, a
  cookie nonce that differs from the state's, and a state older than
  `STATE_EXPIRY_MS` — each 400 with no token exchange; a matching cookie
  passes the gate and reaches the exchange; flow cookies cleared.
- **Init + units**: init sets `oauth_state` and its state verifies against
  that nonce; PKCE sends an S256 challenge; `generateState`/`verifyState`
  round-trip; `exchangeCode` sends `code_verifier`.

## Manual checks after secrets are set

Moved from `SKILL.md` Step 15. These need live OAuth credentials, so they do
not gate the skill:

1. Run the dev server: `npm run dev` (or `npx wrangler dev`)
2. Navigate to `/login` — confirm the correct provider buttons appear.
3. Click a provider button — confirm redirect to the OAuth consent screen.
4. Complete the OAuth flow — confirm redirect to the default post-login path.
5. Call `GET /api/me` — confirm user fields are returned.
6. Click sign out — confirm redirect to `/` and session cookie is cleared.
7. Attempt to access a protected route without a session — confirm redirect
   to `/login?returnTo=<path>`.

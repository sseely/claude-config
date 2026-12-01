# Compliance test cases

Moved from compliance-setup SKILL.md Step 6b (P3-99). Each template below is
written to the target path; the bullets are what it asserts.

Tests use `truncateAll`, `query`, `createUser` from `test/helpers/db.ts` and
`createUserWithSession` from `test/helpers/fixtures_auth.ts`.

- `~/.claude/skills/compliance-setup/backend/routes_me.test.ts` →
  `test/routes/me.test.ts`: consent gate (consent is the
  `users.terms_accepted_at` column, not a cookie): `isConsentRequired` is true
  for a new user, POST /api/me/consent sets `terms_accepted_at`, and the gate
  then reports false; export returns 200 with the expected payload
  shape; delete soft-deletes the row (`deleted_at` set) and calls
  `revokeAllSessions` (assert via `getSessionUserId` returning `null` for
  the prior session token); restore un-deletes the row and clears
  `has_recovery_backup` / `recovery_backup_expires_at`.
- `~/.claude/skills/compliance-setup/backend/routes_sbom.test.ts` →
  `test/routes/sbom.test.ts`: a first request returns 201; a second request
  inside the 30-day window returns 429; a request 31 days later returns 201;
  two concurrent requests for one user yield one 201, one 429 and one row; the
  status endpoint reflects the most recent request.
- `~/.claude/skills/compliance-setup/backend/routes_feedback.test.ts` →
  `test/routes/feedback.test.ts`: valid rating → 201 and a row; rating 0 / 6 /
  non-number → 400 and no row; invalid JSON → 400; the same `(user, poll_id)`
  twice → one row with the second rating. **ADAPT** `createPoll` if you
  enabled the optional `poll_id` FK.
- `~/.claude/skills/compliance-setup/backend/sbom_cron.test.ts` →
  `test/scheduled/sbom_cron.test.ts`: a 429 is retried after its
  `Retry-After` delay; a 5xx is retried and stops after 3 attempts; other 4xx
  and the presigned-URL placeholder are terminal; the attempt count and next
  attempt time are persisted.
- `~/.claude/skills/compliance-setup/backend/account_cleanup.test.ts` →
  `test/scheduled/account_cleanup.test.ts`: an account past its recovery
  window loses its R2 backup and then its row; accounts inside the window and
  active accounts are kept; a failed backup delete keeps the row for the next
  tick.

Not covered: the R2/SendGrid delivery path of `processPendingSbomRequests`
(blocked by the `generateR2PresignedUrl` placeholder). The coverage gate is
opt-in per testing-setup `COVERAGE_ENFORCE`.

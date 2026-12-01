# auth-setup — Operational Readiness

Moved from `SKILL.md`. Hand this to the user with the summary.

**SLIs to define before going live:**
- Login success rate: % of OAuth callback attempts that result in a valid session (target: >99%)
- Session validation latency p95: time for `requireAuth` to resolve from KV (target: <50ms)
- OAuth callback error rate: % of `/auth/<provider>/callback` requests that return an error (target: <0.1%)
- OAuth state verify-failure rate: % of callbacks rejected by the state gate (`oauth state rejected` warn logs, by `reason`) (target: <0.5%)
- KV error rate: % of `SESSION_STORE` get/put calls that throw (target: <0.1%)

**Key failure modes:**
- KV/session store unavailable → all authenticated requests fail; detected by session validation error rate spike; mitigation: circuit-breaker to a read-only degraded state, surface a login-unavailable page rather than a 500
- OAuth provider outage → login flow broken; detected by OAuth callback error rate exceeding 1%; mitigation: show "Login temporarily unavailable, try again shortly" — do not expose provider error details to the user
- `APP_SECRET` missing or rotated → every in-flight OAuth state fails `bad_mac` (rotation) or init throws (missing); detected by the state verify-failure rate spiking post-deploy; mitigation: validate `APP_SECRET` presence at startup; after a rotation, users simply retry login
- State cookie dropped → callbacks fail `missing_cookie`; detected by that reason dominating verify failures; mitigation: check SameSite/Secure handling (e.g. a non-HTTPS proxy in front of the Worker) and that the callback host matches the init host

## Rollback

**Rollback classification:** Reversible — auth config changes (secrets, KV bindings, provider toggles) can be reverted; session data is not migrated by auth-setup. Step 3's schema change needs a down-migration to roll back:

- If Step 3 created the table: `DROP TABLE IF EXISTS users;` — this deletes every account. Drop tables that reference `users` (e.g. compliance or payments tables) first, or the drop fails.
- If Step 3 altered an existing table: `DROP INDEX IF EXISTS <index>;` for each index it added, then `ALTER TABLE users DROP COLUMN IF EXISTS <column>;` for each column it added. Data in those columns is lost.

Back up the table before running either. Run the down-migration by hand, and never against a remote database without explicit user approval. Do not save it under `src/db/migrations/`: the test harness applies every file there.

---
name: compliance-setup
description: Scaffold GDPR + CRA compliance features into a Cloudflare Workers + Neon + React/Vite project. Covers consent gate, data export, account deletion/restore, user feedback (star rating), SBOM request/delivery, Termly policy pages, Canny feedback widget, and CI jobs (SBOM generation + i18n audit).
user-invocable: true
disable-model-invocation: true
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch
---

Model routing: Sonnet for implementation steps; WebFetch verification steps need no routing.

Scaffold full GDPR + CRA compliance features into this project. Templates live at
`~/.claude/skills/compliance-setup/`. Work through each step in order.

---

## Step 0 — Resume check

Read `~/.claude/skills/_shared/progress-protocol.md` and run its resume
check now for progress file `.compliance-setup-progress.md`. On resume, skip Step 1 and jump
to the first unchecked step. If no progress file exists, continue to
Step 1. Follow the protocol's step execution policy for every step.


---

## Step 1 — Gather inputs

Ask the user for all of the following before writing any files:

| Variable | Description | Example |
|---|---|---|
| `PROJECT_NAME` | SBOM filename prefix (no spaces) | `my-app` |
| `APP_DISPLAY_NAME` | App name shown in emails | `My App` |
| `NOREPLY_EMAIL` | SendGrid from address | `noreply@myapp.com` |
| `TERMLY_COOKIE_ID` | Termly Cookie Policy dataId | `e5b2bd62-...` |
| `TERMLY_PRIVACY_ID` | Termly Privacy Policy dataId | `7695fe09-...` |
| `TERMLY_TERMS_ID` | Termly Terms of Service dataId | `28c6b006-...` |
| `CANNY_APP_ID` | Canny app ID (optional — skip if not using Canny) | `abc123` or blank |
| `CANNY_URL` | Canny public board URL (optional) | `https://feedback.myapp.com` |
| `R2_SBOM_PREFIX` | R2 path prefix for SBOM files | `sbom/latest` |

Also confirm:

10. **Does your `src/db/client.ts` already exist (exporting
    `createDbClient`)?** Every backend template in this skill imports it.
    If missing, stop and scaffold it first before continuing — none of the
    `*-setup` skills in this fleet create it; it is assumed to already be
    part of the base Cloudflare Workers + Neon prototype.

After all inputs are collected, write `.compliance-setup-progress.md` in the
working directory before doing any further work:

```
# Compliance-Setup Progress
repo_root: <output of git rev-parse --show-toplevel>
started: <ISO 8601 timestamp>
collected_inputs: true

## Inputs
<record each collected input as a key: value line>

## Steps
- [ ] verify-external-docs
- [ ] migrations
- [ ] backend-routes
- [ ] frontend-components
- [ ] i18n-keys
- [ ] ci-jobs
- [ ] write-tests
- [ ] verify
```

---

## Step 1b — Verify service integration details against current docs

External service embed snippets, API endpoints, and auth headers drift. Before
templating provider-specific code, WebFetch the current docs for each service
enabled in Step 1 and confirm the embed/init pattern, endpoint, and any required
attributes the templates use:

- Termly — https://help.termly.io/en/articles/8977193-termly-auto-blocker-installation-guide
  — confirm the embed attribute name (`data-tid`/`data-id`) used by `TermlyEmbed.tsx`
  and the Cookie/Privacy/Terms policy pages
- Canny — https://developers.canny.io/install — confirm the widget bootstrap snippet
  and `Identify` call shape used by `CannyFeedback.tsx` (skip if `CANNY_APP_ID` is blank)
- SendGrid — https://docs.sendgrid.com/api-reference/mail-send/mail-send — confirm the
  v3 Mail Send endpoint and auth header used by `sendSbomEmail` in `sbom_cron.ts`
- Cloudflare R2 — https://developers.cloudflare.com/r2/api/s3/presigned-urls/ — confirm
  presigned URL generation via the S3-compatible API used by `generateR2PresignedUrl`

If an embed snippet, endpoint, or parameter name has changed, update the templated
values before relying on them.

Mark `- [x] verify-external-docs`.

---

## Step 2 — Database migrations

Find the next available numeric prefix in `src/db/migrations/` (e.g. if the highest is
`018_`, use `019_`, `020_`, `021_`).

For each migration below, Read the template, then write it to `src/db/migrations/` with
the correct prefix. Do not modify the SQL — it is already idempotent.

1. Read `~/.claude/skills/compliance-setup/migrations/001_consent_fields.sql`
   → write as `src/db/migrations/NNN_consent_fields.sql`

2. Read `~/.claude/skills/compliance-setup/migrations/002_user_feedback.sql`
   → write as `src/db/migrations/NNN_user_feedback.sql`
   → **ADAPT**: if your session/item table is not `polls`, update the FK reference.

3. Read `~/.claude/skills/compliance-setup/migrations/003_sbom_requests.sql`
   → write as `src/db/migrations/NNN_sbom_requests.sql`

4. Read `~/.claude/skills/compliance-setup/migrations/004_audit_logs.sql`
   → write as `src/db/migrations/NNN_audit_logs.sql`

If these columns/tables already exist in `src/db/schema.sql`, skip the corresponding
migration and note it.

Mark `- [x] migrations`.

---

## Step 3 — Backend routes

Read each template and write to `src/routes/`. If the project already has an
`src/routes/me.ts`, merge the handlers from `routes_me.ts` into it rather than
creating a separate file.

The route, audit, and cron templates import `createLogger`/`requestLogger`
from `../logger`. Write `src/logger.ts` from
`~/.claude/skills/_shared/templates/logger.ts` unless it already exists (never
overwrite; keep an old `log()` export as a thin wrapper if other code uses it).

### 3a. Me routes (consent, export, delete, restore)

Read `~/.claude/skills/compliance-setup/backend/routes_me.ts` and apply:
- **ADAPT `buildExportPayload`**: update the data query to include your project's
  primary tables (events, sessions, orders — whatever the user owns). The profile
  and consent sections are generic and do not need changes.
- **ADAPT `handleDeleteAccount`**: null out the OAuth ID columns that your project
  uses. Remove columns that don't exist in your schema.
- **ADAPT cookie clearing**: update the cookie name constant if it differs from
  `COOKIE.SESSION`.

### 3b. Feedback route

Read `~/.claude/skills/compliance-setup/backend/routes_feedback.ts` and write to
`src/routes/feedback.ts`.
- **ADAPT**: if your session FK column is not `poll_id`, rename it in the INSERT
  and the upsert conflict clause.

### 3c. SBOM route

Read `~/.claude/skills/compliance-setup/backend/routes_sbom.ts` and write to
`src/routes/sbom.ts`. No adaptation needed.

### 3d. SBOM cron / scheduled handler

Read `~/.claude/skills/compliance-setup/backend/sbom_cron.ts`.

In `src/index.ts` (or equivalent scheduled handler), add a call to
`processPendingSbomRequests` inside the `scheduled` export. Also add the two helper
functions (`generateR2PresignedUrl`, `sendSbomEmail`) or import them from the route file.

Apply substitutions:
- `PROJECT_NAME` → the value from Step 1
- `R2_SBOM_PREFIX` → the value from Step 1
- `NOREPLY_EMAIL` → the value from Step 1
- `APP_DISPLAY_NAME` → the value from Step 1

### 3e. Register routes

Add these entries to the fetch handler in `src/index.ts` (adapt to the project's
routing pattern):

```
POST   /api/me/consent    → handlePostConsent(request, env, user)
GET    /api/me/export     → handleExportData(request, env, user, ctx)
DELETE /api/me            → handleDeleteAccount(request, env, user, ctx)
POST   /api/me/restore    → handleRestoreAccount(request, env, user, ctx)
POST   /api/feedback      → handleSubmitFeedback(request, env, user)
POST   /api/sbom/request  → handleRequestSbom(request, env, user, ctx)
GET    /api/sbom/status   → handleGetSbomStatus(request, env, user)
```

### 3f. Scheduled cleanup (account deletion)

In the scheduled handler, add a cleanup block that hard-deletes users whose
`recovery_backup_expires_at` has passed and `has_recovery_backup = true`:

```sql
-- IRREVERSIBLE: this hard-deletes accounts soft-deleted via DELETE /api/me.
-- Once executed, user data cannot be recovered (recovery window: 30 days via backup).
-- Require explicit user acknowledgement in the UI before calling DELETE /api/me.
-- Log deletion events with timestamp and hashed user ID for audit trail.
DELETE FROM users
WHERE deleted_at IS NOT NULL
  AND recovery_backup_expires_at < NOW()
  AND has_recovery_backup = true
```

Also delete the R2 backup object for each expired user before removing the row.

Mark `- [x] backend-routes`.

---

## Step 4 — Frontend components

Read each template and write to the project's UI directory. Adapt import paths
(e.g. `../contexts/AuthContext`, `../api`, `../constants/routes`) to match the
project's actual structure.

| Template | Target | Substitutions |
|---|---|---|
| `frontend/TermlyEmbed.tsx` | `ui/src/components/TermlyEmbed.tsx` | none |
| `frontend/CannyFeedback.tsx` | `ui/src/components/CannyFeedback.tsx` | none |
| `frontend/ConsentPage.tsx` | `ui/src/pages/ConsentPage.tsx` | none |
| `frontend/CookiePolicyPage.tsx` | `ui/src/pages/CookiePolicyPage.tsx` | `TERMLY_COOKIE_ID` |
| `frontend/PrivacyPolicyPage.tsx` | `ui/src/pages/PrivacyPolicyPage.tsx` | `TERMLY_PRIVACY_ID` |
| `frontend/TermsPage.tsx` | `ui/src/pages/TermsPage.tsx` | `TERMLY_TERMS_ID` |
| `frontend/SettingsPage_cards.tsx` | merge exports into `ui/src/pages/SettingsPage.tsx` | none |

### 4a. Wire consent gate into App.tsx (or equivalent router)

Inside `RequireAuth` (or the auth guard), add after the unauthenticated redirect:

```tsx
if (user.consent_required) return <Navigate to={ROUTES.CONSENT} replace />;
```

### 4b. Add public routes

```tsx
<Route path={ROUTES.COOKIE_POLICY}  element={<CookiePolicyPage />} />
<Route path={ROUTES.PRIVACY_POLICY} element={<PrivacyPolicyPage />} />
<Route path={ROUTES.TERMS}          element={<TermsPage />} />
<Route path={ROUTES.CONSENT}        element={<ConsentPage />} />
```

### 4c. Add Canny (if CANNY_APP_ID was provided)

Inside `RequireAuth`, render `<CannyFeedback>` only when `VITE_CANNY_APP_ID` is set:

```tsx
const AppID = import.meta.env['VITE_CANNY_APP_ID'] as string | undefined;
// ...
{AppID && <CannyFeedback user={{ id: user.id, name: user.name, email: user.email }} />}
```

### 4d. Footer links

In the Layout footer, add:

```tsx
<Link to={ROUTES.PRIVACY_POLICY}>{t('login.footer.privacy')}</Link>
<Link to={ROUTES.TERMS}>{t('login.footer.terms')}</Link>
<Link to={ROUTES.COOKIE_POLICY}>{t('login.footer.cookies')}</Link>
{CANNY_URL && (
  <a href={CANNY_URL} target="_blank" rel="noopener noreferrer" data-canny-link>
    {t('login.footer.feedback')}
  </a>
)}
```

### 4e. Route constants

Add to `ui/src/constants/routes.ts` (or equivalent):

```ts
CONSENT:        '/consent',
COOKIE_POLICY:  '/cookie-policy',
PRIVACY_POLICY: '/privacy-policy',
TERMS:          '/terms',
```

### 4f. Env vars

Add to `ui/.env.example` (or equivalent):

```
VITE_CANNY_APP_ID=       # optional
VITE_CANNY_FEEDBACK_URL= # optional
```

Add to `wrangler.toml` / `wrangler.jsonc` vars (non-secret values only):

```toml
TERMS_VERSION   = "YYYY-MM"   # bump when ToS changes
PRIVACY_VERSION = "YYYY-MM"   # bump when Privacy Policy changes
R2_ENDPOINT     = ""
R2_BUCKET       = ""
```

**Secrets** — never declare these in `[vars]` (a var and a secret must not
share a name). Set them per deployed Worker with:

```bash
npx wrangler secret put R2_ACCESS_KEY_ID
npx wrangler secret put R2_SECRET_ACCESS_KEY
npx wrangler secret put SENDGRID_API_KEY
```

For local dev, write `.dev.vars.example` next to the Wrangler config, listing
the names with empty values; developers copy it to `.dev.vars` and fill it in:

```
R2_ACCESS_KEY_ID=
R2_SECRET_ACCESS_KEY=
SENDGRID_API_KEY=
```

`.dev.vars` must never be committed. Check the project `.gitignore`; if it does
not already ignore it, add these lines (the negation keeps the example tracked):

```
.dev.vars
.dev.vars.*
!.dev.vars.example
```

Add R2 binding for user backup data:

```toml
[[r2_buckets]]
binding    = "R2_USER_BACKUPS"
bucket_name = "your-user-backups-bucket"
```

Also add the `consent_required` flag to the `/api/me` response — return
`consent_required: user.terms_accepted_at === null` alongside the existing user fields.

Mark `- [x] frontend-components`.

---

## Step 5 — i18n keys

Read `~/.claude/skills/compliance-setup/i18n/en_auth_consent.json` and
`~/.claude/skills/compliance-setup/i18n/en_settings_compliance.json`.

1. Find all locale directories under `ui/src/i18n/locales/` (use Glob).
2. For each locale:
   - Merge the `consent` block and `login.footer` block into `auth.json`.
   - Merge the `privacy`, `export`, `sbom`, and `danger` blocks into `settings.json`.
   - Translate each new key into the target language.
   - For RTL languages (Arabic `ar`, Urdu `ur`), check the existing file's
     encoding style (some store non-ASCII as `\uXXXX`) and match it.
3. Do not overwrite existing keys — only add the missing ones.

This skill is the single owner of `login.footer.{privacy,terms,cookies}`;
auth-setup and brand-knowvah reference these keys and never define them. The
`login.footer.feedback` key also lives here.

Mark `- [x] i18n-keys`.

---

## Step 6 — CI jobs

Read `~/.claude/skills/compliance-setup/github/workflow_sbom.yml` and
`~/.claude/skills/compliance-setup/github/workflow_i18n_audit.yml`.

Open `.github/workflows/ci.yml` and merge both jobs in at the end of the `jobs:` block.

Apply substitutions to the SBOM job:
- `PROJECT_NAME` → the value from Step 1
- Confirm the R2 secret/var names (`R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`,
  `R2_ENDPOINT`, `R2_BUCKET`) match what is configured in the GitHub repo settings.
  Adjust if different.

For the i18n-audit job:
- Confirm `npm run i18n:check` exists in `ui/package.json`. If it doesn't, note
  this to the user and skip that job — they'll need to add the script first.

Mark `- [x] ci-jobs`.

---

## Step 6b — Write tests

Requires testing-setup's foundation phase (`test/helpers/db.ts`). If it does
not exist, skip this step, leave `write-tests` unchecked, and say so in the
summary.

If `test/helpers/fixtures_auth.ts` does not exist, copy
`~/.claude/skills/testing-setup/test/helpers/fixtures_auth.ts` there (it exports
`createUserWithSession`). Tests use `truncateAll`, `query`, `createUser` from
`test/helpers/db.ts` and `createUserWithSession` from `fixtures_auth.ts`. Write:

- `~/.claude/skills/compliance-setup/backend/routes_me.test.ts` →
  `test/routes/me.test.ts`: export returns 200 with the expected payload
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
  twice → one row with the second rating. **ADAPT** `createPoll` to your
  session/item table.
- **Consent gate test**: call a data endpoint without consent cookie — assert the appropriate gate response.

`sbom_cron.ts` and `services_audit.ts` are not covered; the coverage gate is
opt-in per testing-setup `COVERAGE_ENFORCE`.

Mark `- [x] write-tests`.

## Step 7 — Verify

**Failure policy: if `npx tsc --noEmit` or `npm run build` fails, stop immediately
and report the full error output. Do not continue. The user must resolve the issue
and re-run (Step 0 will resume from this step).**

1. Run `npx tsc --noEmit` — fix any type errors before proceeding.
2. Run `npm run build` (or equivalent) and confirm TypeScript compiles cleanly.
3. If compliance test files exist (`test/routes/me.test.ts`,
   `test/routes/feedback.test.ts`, `test/routes/sbom.test.ts`), run them.
4. Confirm `generateR2PresignedUrl` has been replaced with a real
   implementation before this project's first production SBOM delivery —
   the template throws until it is.
5. Summarise:
   - What was created
   - What ADAPT comments remain and need manual attention
   - Vars to set in `wrangler.toml` (`TERMS_VERSION`, `PRIVACY_VERSION`,
     `R2_ENDPOINT`, `R2_BUCKET`) and secrets to set with `wrangler secret put`
     (`R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `SENDGRID_API_KEY`) before
     the feature is live
   - Not covered by tests: `sbom_cron.ts`, `services_audit.ts` (coverage gate
     is opt-in per testing-setup `COVERAGE_ENFORCE`)
   - Whether the i18n:check script is missing (action required)

Mark `- [x] verify`.

---

## Operational Readiness

**SLI examples:**
- Consent endpoint success rate: % of POST /api/me/consent calls returning 2xx
- Data export delivery rate: % of export requests where R2 URL is returned within 60s
- Account deletion processing rate: % of scheduled cleanup jobs completing without error

**Key failure modes:**
- R2 presigned URL generation fails → export hangs; detected by export request timeout rate; mitigation: check R2 bucket permissions and CORS config
- SBOM generation cron fails → requests never fulfilled; detected by sbom_requests rows stuck in pending state > 24h; mitigation: check cron binding in wrangler.toml
- Consent flag not persisted → users re-prompted on every session; detected by repeated consent events per user; mitigation: verify DB write in handlePostConsent

**Rollback classification:** Mixed — consent/export/feedback routes are reversible. Account deletion (Step 3f) is irreversible once executed — deleted user data cannot be recovered. See IRREVERSIBLE note at Step 3f.

---

## Cleanup

Delete `.compliance-setup-progress.md` per the progress protocol.

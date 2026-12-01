---
name: compliance-setup
description: Scaffold GDPR + CRA compliance features into a Cloudflare Workers + Neon + React/Vite project. Covers consent gate, data export, account deletion/restore, user feedback (star rating), SBOM request/delivery, Termly policy pages, Canny feedback widget, and an SBOM generation CI workflow.
user-invocable: true
disable-model-invocation: true
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch
model: sonnet
---

Scaffold full GDPR + CRA compliance features into this project. Templates live at
`~/.claude/skills/compliance-setup/`. Work through each step in order.

---

## Step 0 — Resume check

Read `~/.claude/skills/_shared/progress-protocol.md` and run its resume
check now for progress file `.compliance-setup-progress.md`. On resume,
skip Step 1 (inputs); jump to the first unchecked id. If no progress file
exists, continue to Step 1. Follow the protocol's step execution policy for
every step.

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
    a synchronous `createDbClient(env)` and a `DbClient` with `query` and
    `transaction(fn)`, per project-bootstrap's base-prototype contract)?**
    Every backend template in this skill imports it; never `await` it.
    If missing, stop and scaffold it first before continuing — none of the
    `*-setup` skills in this fleet create it; it is assumed to already be
    part of the base Cloudflare Workers + Neon prototype.

After all inputs are collected, write `.compliance-setup-progress.md` in the
working directory before doing any further work:

```
# Compliance-Setup Progress
repo_root: <output of git rev-parse --show-toplevel, else pwd>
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

Follow the progress protocol's `## Migrations` rule: write each migration to
`src/db/migrations/NNN_<name>.sql` with the next free 3-digit prefix, in the
order below (highest `018_` means `019_`, `020_`, `021_`, `022_`). Never apply
one to a remote database without explicit user approval; the test harness
(`test/globalSetup.ts`) applies them to the test database.

For each migration below, Read the template, then write it with the correct
prefix. The SQL is idempotent; keep it that way when you apply an ADAPT edit.

1. Read `~/.claude/skills/compliance-setup/migrations/001_consent_fields.sql`
   → write as `src/db/migrations/NNN_consent_fields.sql`

2. Read `~/.claude/skills/compliance-setup/migrations/002_user_feedback.sql`
   → write as `src/db/migrations/NNN_user_feedback.sql`
   → **ADAPT**: the `poll_id` FK is optional; add `REFERENCES <table>(id)` only
   if your session/item table exists, and rename `poll_id` to match it.

3. Read `~/.claude/skills/compliance-setup/migrations/003_sbom_requests.sql`
   → write as `src/db/migrations/NNN_sbom_requests.sql`

4. Read `~/.claude/skills/compliance-setup/migrations/004_audit_logs.sql`
   → write as `src/db/migrations/NNN_audit_logs.sql`

If these columns/tables already exist in `src/db/schema.sql`, skip the corresponding
migration and note it. An existing `sbom_requests` without `attempt_count` and
`next_attempt_at` needs a new migration adding them (`ADD COLUMN IF NOT EXISTS`).

Mark `- [x] migrations`.

---

## Step 3 — Backend routes

Read each template and write to `src/routes/`. If the project already has an
`src/routes/me.ts`, merge the handlers from `routes_me.ts` into it rather than
creating a separate file.

The route, audit, and cron templates import `createLogger`/`requestLogger`/
`idForLog` from `../logger`. Write `src/logger.ts` from
`~/.claude/skills/_shared/templates/logger.ts` unless it already exists (never
overwrite; keep an old `log()` export as a thin wrapper if other code uses it;
add `idForLog` from the shared template if it is missing).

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
`src/routes/sbom.ts`. No adaptation needed. Its rate-limit lock runs inside
`db.transaction(...)`; keep it there.

### 3d. SBOM cron / scheduled handler

Read `~/.claude/skills/compliance-setup/backend/sbom_cron.ts` and write it to
`src/scheduled/sbom_cron.ts`. In `src/index.ts` (or equivalent scheduled
handler), import `processPendingSbomRequests` and call it inside the
`scheduled` export. Failed deliveries retry up to 3 attempts (429 waits for
`Retry-After`), tracked in `sbom_requests.attempt_count`.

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

Read `~/.claude/skills/compliance-setup/backend/account_cleanup.ts` and write
it to `src/scheduled/account_cleanup.ts`. In the scheduled handler, import
`purgeExpiredAccounts` and call it. It hard-deletes users whose
`recovery_backup_expires_at` has passed and `has_recovery_backup = true`,
deleting each R2 backup object before the row, and logs each deletion with a
timestamp and truncated user ID. **ADAPT** per its header comment.

**IRREVERSIBLE:** once executed, user data cannot be recovered (recovery
window: 30 days via backup). Require explicit user acknowledgement in the UI
before calling DELETE /api/me.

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
`consent_required: isConsentRequired(user)` (exported by `src/routes/me.ts`)
alongside the existing user fields.

Mark `- [x] frontend-components`.

---

## Step 5 — i18n keys

Read `~/.claude/skills/compliance-setup/i18n/en_auth_consent.json` and
`~/.claude/skills/compliance-setup/i18n/en_settings_compliance.json`.

1. In the English locale (`ui/src/i18n/locales/en/`):
   - Merge the `consent` block and `login.footer` block into `auth.json`.
   - Merge the `privacy`, `export`, `sbom`, and `danger` blocks into `settings.json`.
   - Do not overwrite existing keys — only add the missing ones.
2. Generate the other locales with i18n-setup's translate script; do not
   hand-translate. `--force` regenerates the whole namespace from English:
   ```bash
   (cd ui && ANTHROPIC_API_KEY=<key> npm run translate -- --ns auth --force)
   (cd ui && ANTHROPIC_API_KEY=<key> npm run translate -- --ns settings --force)
   ```
   If `ANTHROPIC_API_KEY` is not available, skip this and list it under
   `## Manual checks after secrets are set` in the summary.

This skill is the single owner of `login.footer.{privacy,terms,cookies}`;
auth-setup and brand-knowvah reference these keys and never define them. The
`login.footer.feedback` key also lives here.

Mark `- [x] i18n-keys`.

---

## Step 6 — CI jobs

Read `~/.claude/skills/compliance-setup/github/workflow_sbom.yml` and write it
to `.github/workflows/sbom.yml` as its own workflow. Do not touch
`.github/workflows/ci.yml`: testing-setup owns it, including the `i18n-audit`
job.

Apply substitutions:
- `PROJECT_NAME` → the value from Step 1
- Confirm the R2 secret/var names (`R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`,
  `R2_ENDPOINT`, `R2_BUCKET`) match what is configured in the GitHub repo settings.
  Adjust if different.

Mark `- [x] ci-jobs`.

---

## Step 6b — Write tests

Requires testing-setup's foundation phase (`test/helpers/db.ts`). If it does
not exist, skip this step, leave `write-tests` unchecked, and say so in the
summary.

If `test/helpers/fixtures_auth.ts` does not exist, copy
`~/.claude/skills/testing-setup/test/helpers/fixtures_auth.ts` there (it exports
`createUserWithSession`). Read
`~/.claude/skills/compliance-setup/references/test-cases.md` and write each
test template it lists to its target path (`test/routes/` for the three route
tests, `test/scheduled/` for `sbom_cron` and `account_cleanup`).

Mark `- [x] write-tests`.

## Step 7 — Verify

**Failure policy: if a gating check fails, stop immediately and report the
full error output. Do not continue. The user must resolve the issue and re-run
(Step 0 will resume from this step).**

Gating checks (no live credentials needed):
1. `npx tsc --noEmit` — fix any type errors before proceeding.
2. `npx vitest run test/routes/me.test.ts test/routes/feedback.test.ts
   test/routes/sbom.test.ts test/scheduled/sbom_cron.test.ts
   test/scheduled/account_cleanup.test.ts` (the files written in Step 6b; if
   Step 6b was skipped, report this check under `Not run:`).

Summarise:
- `Checks run:` each gating command and its result; `Not run:` each skipped
  check and why
- What was created
- What ADAPT comments remain and need manual attention
- Vars to set in `wrangler.toml` (`TERMS_VERSION`, `PRIVACY_VERSION`,
  `R2_ENDPOINT`, `R2_BUCKET`) and secrets to set with `wrangler secret put`
  (`R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `SENDGRID_API_KEY`) before
  the feature is live
- Operational readiness notes: Read
  `~/.claude/skills/compliance-setup/references/operational-readiness.md`
  (SLIs, failure modes, rollback classification) and pass them on
- The `## Manual checks after secrets are set` list below

Mark `- [x] verify`.

## Manual checks after secrets are set

Not gating; the user runs these once live credentials exist.
- Replace `generateR2PresignedUrl` with a real implementation before the
  first production SBOM delivery — the template throws until it is.
- Run the translate commands from Step 5 if they were skipped.
- Request an SBOM and confirm the email arrives with working R2 links.

---

## Cleanup

Delete `.compliance-setup-progress.md` per the progress protocol.

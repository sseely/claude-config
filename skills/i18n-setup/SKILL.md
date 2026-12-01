---
name: i18n-setup
description: Scaffold i18n infrastructure into a React/Vite project. Sets up i18next with 18 locales (en + 17), lazy-loading, browser language detection, localStorage persistence, a Claude-powered translate script, an audit script, and an optional server-side language preference endpoint. Keeps NAMESPACES in sync across all three files that reference them.
user-invocable: true
disable-model-invocation: true
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
model: sonnet
---

Scaffold i18n infrastructure into this project. Templates live at
`~/.claude/skills/i18n-setup/`. Work through each step in order.

## Preconditions

Step 8 (backend language route) and Step 8b (its test) need auth-setup's
outputs: the `users` table, `GET /api/me`, `src/types.ts` (the `Env`/`User`
types) and the auth middleware. project-bootstrap runs auth-setup before
i18n-setup for this reason. When running this skill on its own with
server-side persistence = yes, confirm those four exist before Step 8; if not,
run auth-setup first. Persistence = no needs none of them.

---

## Step 0 — Resume check

Read `~/.claude/skills/_shared/progress-protocol.md` and run its resume
check now for progress file `.i18n-setup-progress.md`. On resume, skip Step 1 (inputs); jump to the first unchecked id. If no
progress file exists, continue to Step 1. Follow the protocol's step execution policy for every step.


---

## Step 1 — Gather inputs

Ask the user for:

1. **Initial namespaces** — what logical groupings does the UI need?
   Default suggestion: start with `common` and add more as features are built.
   Each namespace becomes one JSON file per locale (e.g. `common.json`, `auth.json`).

2. **Server-side language persistence** — should the chosen language be stored on
   the user's account (requires a `preferred_language` column on the users table
   and a `PATCH /api/me/language` endpoint)?
   Answer: yes / no.

3. **Storage key name** — what key is used for localStorage?
   Default: `lang`. (Will be written as `STORAGE_KEYS.LANG` — confirm the storage
   constants file location.)

After all questions are answered, write `.i18n-setup-progress.md` in the
working directory before doing any further work:

```
# i18n-Setup Progress
repo_root: <git rev-parse --show-toplevel, else pwd>
started: <ISO 8601 timestamp>
collected_inputs: true

## Inputs
<record each collected input as a key: value line>

## Steps
- [ ] verify-i18next-docs
- [ ] install-dependencies
- [ ] locale-file-structure
- [ ] core-i18n-module
- [ ] manifest-and-dynamic-keys
- [ ] language-switcher
- [ ] scripts
- [ ] backend-language-route
- [ ] language-route-test
- [ ] wire-into-app
- [ ] generate-translations
- [ ] verify
- [ ] summarise
```

---

## Step 1b — Verify i18next against current docs

i18next's initialization options and plugin surface drift across major
versions, and the detector/backend plugins version independently of the core.
Before templating the i18n module, WebFetch the current docs and confirm the
`init()` options, the lazy-loading backend API, and the language-detector
option names the templates use:

- i18next — https://www.i18next.com/overview/configuration-options
- React bindings — https://react.i18next.com/latest/using-with-hooks

If an option has been renamed or deprecated, update the templated values
before relying on them.

Mark `- [x] verify-i18next-docs`.

---

## Step 2 — Install dependencies

Pick each pin `<V>` from `npm view <pkg> version` (the latest release), then
record the chosen versions in the progress file `## Inputs` (and the decision
journal when running under a mission). `react-i18next` peers on a minimum
`i18next` (`npm view react-i18next peerDependencies`); the picked i18next must
satisfy it.
(Checked 2026-11-30: i18next 27.2.10, react-i18next 18.0.3 needs
i18next >= 27.0.1, @anthropic-ai/sdk 1.15.0, tsx 4.23.15. Re-run `npm view`
and use a newer version if one exists.)

```bash
cd ui && npm install i18next@<V> react-i18next@<V>
npm install --save-dev @anthropic-ai/sdk@<V> tsx@<V>
```

`@anthropic-ai/sdk` and `tsx` are dev-only — used only by the translate script.

Mark `- [x] install-dependencies`.

---

## Step 3 — Directory structure

Create the locale directory for all 18 languages:

```
ui/src/i18n/
  locales/
    en/   es/   fr/   de/   nl/   it/
    pt-BR/  pt-PT/  hi/   zh-CN/  ja/
    ar/   bn/   ru/   ur/   id/   tr/   ko/
```

For each namespace the user specified in Step 1, create an empty starter file in
`locales/en/<namespace>.json`. Read
`~/.claude/skills/i18n-setup/locales/en_common.json` for the minimal shape, then
adapt it — add at minimum a `loading` key so the audit script has something to verify.

Mark `- [x] locale-file-structure`.

---

## Step 4 — Core i18n module

Read `~/.claude/skills/i18n-setup/src/i18n_supported_languages.ts` → write
verbatim to `ui/src/i18n/i18n_supported_languages.ts`. It has no browser or
i18next imports by design — it must also be importable from a Workers
backend route (Step 8), so no adaptation should introduce one.

Read `~/.claude/skills/i18n-setup/src/i18n_index.ts`.

Adapt and write to `ui/src/i18n/index.ts`:
- Replace the single `common` namespace with the full list from Step 1.
- Add one `import` per namespace from `./locales/en/<ns>.json`.
- Add one `import()` call per namespace inside `loadLocale`.
- Add one entry per namespace in `resources.en`.
- If server-side persistence is **no**: remove the `persistLanguageToServer` function
  and its call sites. The `changeLanguage` function still saves to localStorage.
- If server-side persistence is **yes**: keep `persistLanguageToServer` and adapt the
  cookie name check to match the project's session cookie name.
- Adapt the `STORAGE_KEYS.LANG` import path to match where storage constants live.

Mark `- [x] core-i18n-module`.

---

## Step 5 — Manifest and dynamic keys

Read `~/.claude/skills/i18n-setup/src/i18n_manifest.ts` → write to
`ui/src/i18n/manifest.ts`. No changes needed — it starts intentionally sparse.

Read `~/.claude/skills/i18n-setup/src/i18n_dynamic_keys.ts` → write to
`ui/src/i18n/dynamic-keys.ts`. No changes needed.

Mark `- [x] manifest-and-dynamic-keys`.

---

## Step 6 — LanguageSwitcher component

Read `~/.claude/skills/i18n-setup/src/LanguageSwitcher.tsx` → write to
`ui/src/components/LanguageSwitcher.tsx`.

Adapt the import paths (`../i18n`, `../constants/storage`) to match the project.

If the project uses a different design system (no CSS variables like `var(--border)`),
update the inline styles to match.

Mark `- [x] language-switcher`.

---

## Step 7 — Scripts

Read `~/.claude/skills/i18n-setup/scripts/i18n-audit.ts` → write to
`ui/scripts/i18n-audit.ts`.
- Update the `NAMESPACES` array to match Step 1.

Read `~/.claude/skills/i18n-setup/scripts/translate.ts` → write to
`ui/scripts/translate.ts`.
- Update the `NAMESPACES` array to match Step 1.
- Update the `SYSTEM_PROMPT` app description to match the project name and purpose.
- Also copy `~/.claude/skills/i18n-setup/scripts/translate.test.ts` →
  `ui/scripts/translate.test.ts` (stub-client tests for `requestTranslation`;
  needs the project's Vitest — skip the copy if none is installed).

Read `~/.claude/skills/i18n-setup/scripts/check-namespaces.ts` → write to
`ui/scripts/check-namespaces.ts`. No adaptation needed — it re-parses
`NAMESPACES` out of the two files above and `src/i18n/index.ts`, so it stays
correct as long as their `NAMESPACES` arrays are kept in the
`const NAMESPACES = [ ... ]` shape.

Add to `ui/package.json` scripts:

```json
"translate":  "tsx scripts/translate.ts",
"i18n:check": "tsx scripts/i18n-audit.ts",
"i18n:check-namespaces": "tsx scripts/check-namespaces.ts"
```

Mark `- [x] scripts`.

---

## Step 8 — Backend language route (if server-side persistence is yes)

Read `~/.claude/skills/i18n-setup/backend/routes_me_language.ts`.

Write to `src/routes/me_language.ts` (or merge into an existing `src/routes/me.ts`).
Adjust the `SUPPORTED_LANGUAGES` import path to this project's actual
distance from the route file to `ui/src/i18n/i18n_supported_languages.ts`
(the default template assumes `src/routes/` and `ui/src/i18n/` as siblings
under the project root).

Write the column as a migration, never edited into an existing one: create
`src/db/migrations/NNN_users_preferred_language.sql` (`NNN` = next free
3-digit prefix, per the progress protocol's Migrations section) with:

```sql
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS preferred_language VARCHAR(10) NOT NULL DEFAULT 'en';
```

Do not apply it to a remote database (any `$DATABASE_URL` that is not the
local test database) without explicit user approval. The test harness
(`test/globalSetup.ts`) applies the file to the test database.

Register the route in `src/index.ts`:

```
PATCH /api/me/language → handlePatchLanguage(request, env, user)
```

On login / session restore, read `preferred_language` from the DB and include it
in the `/api/me` response so the frontend can restore the user's saved language on
next visit. In `ui/src/i18n/index.ts`, update the initialisation to prefer the
server value over the localStorage value when available.

Mark `- [x] backend-language-route`.
(Skip this mark if server-side persistence is no — the step was intentionally skipped.)

---

## Step 8b — Test the language endpoint (if server-side persistence is yes)

Requires testing-setup's foundation phase (`test/helpers/db.ts`). If it does
not exist, skip this step, leave `language-route-test` unchecked, and say so
in the summary.

Write a test for `handlePatchLanguage` using the project's existing test
framework (e.g. Vitest with the Workers pool). Cover at minimum:

- **Valid update → 200 + persisted**: `PATCH /api/me/language` with a supported
  locale (e.g. `{ "language": "es" }`) for an authenticated user returns 200,
  and `preferred_language` is `es` when read back from the DB (assert the
  persisted value, not just the response).
- **Invalid locale → 400**: an unsupported/malformed locale (e.g.
  `{ "language": "zz" }` or a non-string) returns 400 and does **not** change
  the stored value.
- **Unauthenticated → 401**: no session returns 401 (no write).

`backend/routes_me_language.test.ts` already covers the first two cases
against a real test-database row (testing-setup's `createUser`/`query`
helpers) — copy it to `src/routes/me_language.test.ts`, adjusting only the
`Env`/`User` import path, and add the unauthenticated-401 case for however
this project's router wires auth middleware in front of the handler.

Validate the locale against `SUPPORTED_LANGUAGES` (Step 4/5's isomorphic
module), not an ad-hoc check, so the test and the route share one source of
truth.

Mark `- [x] language-route-test`.
(Skip this mark if server-side persistence is no — the step was intentionally skipped.)

---

## Step 9 — Wire into the app

In `ui/src/main.tsx` (or `App.tsx`), add:

```ts
import './i18n'; // side-effect import — must run before any component renders
```

This ensures i18next is initialised before the React tree mounts.

Mark `- [x] wire-into-app`.

---

## Step 10 — Generate translations

Run the translate script to generate all 17 non-English locales:

```bash
cd ui && ANTHROPIC_API_KEY=<key> npm run translate
```

If `ANTHROPIC_API_KEY` is not available right now, skip this step and note that
the user should run it before shipping. The audit script will fail until translations
exist for all locales, so add a note that CI will be red until then.

Mark `- [x] generate-translations`.
(If the step was skipped due to missing API key, leave it `[ ]` so it can be
resumed later.)

---

## Step 11 — Verify

Mark `- [x] verify` once every check below passes.

**Failure policy: if a step's verify check fails, stop and report the full error
output. Do not continue to the next check or attempt a commit. The user must
resolve the issue and re-run (Step 0 will resume from the last completed step).**

The gating verify is `npx tsc --noEmit` plus `npx vitest run` on this skill's
test files. Run `npx tsc --noEmit` first — fix any type errors before
proceeding.

```bash
cd ui && npx vitest run scripts/translate.test.ts
# plus src/routes/me_language.test.ts when server-side persistence is yes
```

```bash
cd ui && npm run i18n:check-namespaces
```

Should print: `✓ NAMESPACES match across 3 files: [...]`. A failure here means
`src/i18n/index.ts`, `scripts/i18n-audit.ts`, and `scripts/translate.ts` have
drifted out of sync — update whichever one is stale.

In the Step 12 summary, list what ran under `Checks run:` and anything
skipped under `Not run:`.

## Manual checks after secrets are set

These need a live `ANTHROPIC_API_KEY`, so they are not part of the gate. Run
them once Step 10 has generated translations:

```bash
cd ui && npm run i18n:check
```

Should print: `✓ All 17 locales × N namespaces are in sync with English.`

If it fails with `MISSING FILE` errors, translations haven't been generated yet
(Step 10 was skipped). That's expected — note it under `Not run:` for the user.

---

## Operational Readiness — `PATCH /api/me/language`

Applies only when server-side persistence (Step 8) was wired.

**SLIs:**
- Error rate: % of `PATCH /api/me/language` requests returning ≥500 (target: <0.1%).
- Latency p95: time to validate + persist `preferred_language` (target: <100ms).

**Key failure modes:**
- DB unavailable / write fails → preference not saved; detected by the endpoint's
  5xx rate; mitigation: the frontend already falls back to the localStorage value,
  so the UI language is unaffected — retry the write on next change.
- Unvalidated locale persisted → frontend loads a missing locale bundle and shows
  keys; detected by a spike in 400s (if validation is correct) or client-side
  missing-key errors (if not); mitigation: validate against the manifest list.

**Rollback:** Reversible — revert the deploy. The `preferred_language` column is
additive with a default of `'en'`, so leaving it in place is harmless if the
route is removed.

---

## Step 12 — Summarise

Mark `- [x] summarise`, then report:
- Namespaces created
- Whether server-side persistence was wired
- Whether translations were generated or need to be run manually
- Any ADAPT comments that still need attention
- `Checks run:` the verify commands that passed; `Not run:` any skipped, each
  with its reason
- The three files that must stay in sync whenever a namespace is added:
  `src/i18n/index.ts`, `scripts/translate.ts`, `scripts/i18n-audit.ts` — run
  `npm run i18n:check-namespaces` after editing any of them to verify

---

## Cleanup

Delete `.i18n-setup-progress.md` per the progress protocol.

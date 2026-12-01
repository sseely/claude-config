---
name: testing-setup
description: Scaffold Vitest with the Cloudflare Workers testing plugin, Istanbul coverage, ESLint, Prettier, husky pre-commit hooks, shared test helpers, Docker Compose for local services, and a GitHub Actions CI workflow into a Cloudflare Workers + Neon + React/Vite project.
user-invocable: true
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
disable-model-invocation: true
model: sonnet
---

# /testing-setup

Scaffold testing infrastructure into a Cloudflare Workers + Neon PostgreSQL +
React/Vite project. Installs Vitest with the Workers testing plugin, a 90%
backend coverage target (CI-enforced when `COVERAGE_ENFORCE=1`), Istanbul coverage (v8 is incompatible with Workerd), ESLint with
TypeScript and React Hooks rules, Prettier, husky pre-commit hooks, shared
test helpers with fixture builders, Docker Compose for local services, and a
GitHub Actions CI workflow.

## Phases

The skill runs in two phases so other setup skills can write tests against
`test/helpers/db.ts` before CI exists:

- **foundation** — Steps 1 (reduced), 1b, 2, 3, 4, 5, 6, 7, 7b: vitest config,
  `test/globalSetup.ts`, `test/helpers/db.ts`, `docker-compose.yml`, and a
  foundation verify.
- **ci-coverage** — Steps 8–13: ESLint, Prettier/husky, scripts, CI workflow,
  bootstrap test, verify. Also asks the CI-only input questions (Q5, Q6).

Skill argument: `foundation`, `ci`, or nothing (= both, foundation first).
`project-bootstrap` runs `foundation` first and `ci` last. With a single
phase argument, run only that phase's steps and skip the other's steps (leave
them unchecked in the progress file).

---

## Step 0 — Resume check

Read `~/.claude/skills/_shared/progress-protocol.md` and run its resume
check now for progress file `.testing-setup-progress.md`. On resume, skip
Step 1 (inputs); jump to the first unchecked id. If no progress file exists,
continue to Step 1. Follow the protocol's step execution policy for every step.

---

## Step 1 — Gather inputs

Ask the questions for the phase being run before doing any work. When invoked
by `project-bootstrap`, take answers from its collected inputs and selection
(Stripe = yes iff `payments-setup` selected, KV = yes iff `auth-setup`
selected, i18n = yes iff `i18n-setup` selected) instead of asking.

**Foundation phase:**

1. **Does the project use PostgreSQL?** (Neon or otherwise) — determines
   whether `globalSetup.ts` and Docker Compose are needed. Yes/No.
2. **Does the project use Stripe?** (from `payments-setup`) — determines
   whether `stripe-mock` goes in Docker Compose and CI, and whether
   `STRIPE_BASE_URL` and Stripe bindings go in `vitest.config.ts`. Yes/No.
3. **Does the project use KV?** (from `auth-setup`) — determines what goes
   in `miniflare.kvNamespaces`. If yes, list the binding names.
4. **Does the project use Durable Objects?** — the Workers testing plugin
   isolates storage per test file by default, so no config is needed for the
   common case. If yes, do any tests need to *share* DO or KV state across
   test files (not just within one file)? Yes/No.
7. **What env vars need test values?** List any project-specific bindings
   beyond the standard ones (DB, Stripe, KV). Provide placeholder values if
   secrets — they can be filled in later.
9. **DB credentials for local dev** — used in Docker Compose, `globalSetup.ts`,
   and the `DATABASE_URL` default. (default: user=dev, password=devpass,
   db=myapp — confirm or change)

**ci-coverage phase:**

5. **Is there a Python service?** — determines whether the CI workflow needs
   a `python-tests` job. If yes, what is the path to the service and its
   `requirements.txt`?
6. **Has `i18n-setup` been run?** — determines whether the `i18n-audit`
   CI job is included. Yes/No.

(Question numbers are stable ids referenced by later steps; Q8, the table
list, no longer exists — `truncateAll()` discovers tables itself.) If the
ci-coverage phase runs alone, also read the foundation answers from the
progress file `## Inputs`.

After all questions are answered, write `.testing-setup-progress.md` in the
working directory before doing any further work:

```
# Testing-Setup Progress
repo_root: <git rev-parse --show-toplevel, else pwd>
started: <ISO 8601 timestamp>
collected_inputs: true

## Inputs
<record each collected input as a key: value line>

## Steps
### foundation
- [ ] verify-docs
- [ ] read-templates
- [ ] install-dependencies
- [ ] vitest-config
- [ ] global-test-setup
- [ ] test-helpers
- [ ] docker-compose
- [ ] foundation-verify
### ci-coverage
- [ ] eslint
- [ ] prettier-and-husky
- [ ] package-json-scripts
- [ ] github-actions-ci
- [ ] bootstrap-test-file
- [ ] verify
```

The progress file persists across phases: when `ci` runs after `foundation`,
reuse the existing file and answer only Q5–Q6. Record the chosen exact vitest
version `<V>` (Step 3) in `## Inputs`.

---

## Step 1b — Verify Vitest and the Cloudflare Workers testing plugin against current docs

Vitest's config surface and `@cloudflare/vitest-plugin` drift together, and
the plugin tracks Workers runtime changes closely (Step 3 pins the exact
vitest version from `npm view`). Before templating config,
WebFetch the current docs and confirm the plugin package name, the
`cloudflareTest()` entry point, the `miniflare` options block, and the
coverage provider settings the templates use:

- Vitest config — https://vitest.dev/config/
- Workers testing — https://developers.cloudflare.com/workers/testing/vitest-integration/

`@cloudflare/vitest-pool-workers` and its `defineWorkersConfig` /
`poolOptions.workers` config are the predecessor API — that package dropped
its `./config` export, so `defineWorkersConfig` no longer exists. If the docs
show further renames or removals, update the templated values before relying
on them.

Mark `- [x] verify-docs`.

---

## Step 2 — Read the template files

Read all templates before writing any code:

- `config/vitest.config.ts`
- `config/eslint.config.mjs`
- `test/globalSetup.ts`
- `test/helpers/db.ts`
- `test/health.test.ts`
- `docker/docker-compose.yml`
- `github/ci.yml`

Also read the project's existing `package.json` and `wrangler.toml` to
understand what's already installed and what env var names to use.

Mark `- [x] read-templates`.

---

## Step 3 — Install dependencies

<!-- Code review: npm 11.5.2 fails on vitest 5 + @cloudflare/vitest-plugin. Revisit when the pinned npm in CI changes. -->

```bash
# Test runner and Workers testing plugin. @vitest/coverage-istanbul peers on
# its own exact vitest version, so install vitest and the coverage package
# at ONE shared exact version <V>. Pick <V> = the latest `npm view vitest
# version` for which BOTH checks hold, then record it in the progress file
# `## Inputs` (and the decision journal when running under a mission):
#   npm view @vitest/coverage-istanbul@<V> peerDependencies   # { vitest: '<V>' }
#   npm view @cloudflare/vitest-plugin peerDependencies       # range accepts <V>
# (Checked 2026-10-09: <V> = 5.0.3; plugin 1.4.0 accepts ^4.1.0 || ^5.0.0.)
npm install --save-dev --save-exact vitest@<V> @vitest/coverage-istanbul@<V>
npm install --save-dev @cloudflare/vitest-plugin

# ESLint
npm install --save-dev eslint typescript-eslint eslint-plugin-react-hooks

# Formatter and pre-commit hooks
npm install --save-dev prettier husky lint-staged

# PostgreSQL client for test helpers (if using PostgreSQL)
npm install --save-dev pg @types/pg
```

After installing, check if `@cloudflare/vitest-plugin` is already present —
skip that package if so. Same for ESLint if an `eslint.config.*` already
exists. If the project already has `@cloudflare/vitest-pool-workers`
installed, that is the predecessor package — replace it with
`@cloudflare/vitest-plugin` (`npm uninstall @cloudflare/vitest-pool-workers`)
rather than installing both.

Mark `- [x] install-dependencies`.

---

## Step 4 — Vitest config

Write `vitest.config.ts` at the project root from `config/vitest.config.ts`,
adapting:

- Update `miniflare.bindings` to include only the env vars confirmed in step 1.
  Use the same binding names as `wrangler.toml` — miniflare overrides those
  values during tests.
- Update `miniflare.kvNamespaces` with the binding names from step 1 Q3.
  Remove the array if there are no KV namespaces.
- The plugin isolates storage per test file by default — no config needed
  for the common case. If step 1 Q4 said tests must *share* DO or KV state
  across test files, uncomment `maxWorkers: 1` and `isolate: false` in the
  `test` block (Cloudflare's documented pattern for shared state; CLI
  equivalents: `--max-workers=1 --no-isolate`).
- Remove the `STRIPE_BASE_URL` and Stripe bindings if step 1 Q2 was No.
- Update the `DATABASE_URL` default to match the credentials from step 1 Q9
  and the `TEST_PG_PORT` chosen in Step 7 (default 5432). Same for
  `STRIPE_BASE_URL` and `TEST_STRIPE_MOCK_PORT` (default 12111).
- Coverage scope is `src/**/*.ts` (the Worker backend) — leave the `include`
  as is. The frontend needs a jsdom/browser vitest project (out of scope);
  the template carries a commented ADAPT line for adding `ui/src`.
- Thresholds are conditional: the template only sets 90/90/90/90 when
  `COVERAGE_ENFORCE=1`. Keep that shape.
- Add `@cloudflare/vitest-plugin/types` to the project's `tsconfig.json`
  `compilerOptions.types` array, alongside `@cloudflare/workers-types` —
  this provides the ambient Workers test module types. Test files import
  `env` and `exports` from `cloudflare:workers` (`exports.default.fetch()`
  replaces the deprecated `SELF.fetch()`); never import the deprecated `env`
  or `SELF` from the plugin's test module. `exports.default` only type-checks
  once `npx wrangler types` has generated `worker-configuration.d.ts` (it
  declares `mainModule`) and `tsconfig.json` includes that file.
- If a passing run still exits 1 with "This socket has been closed."
  unhandled errors, uncomment the `onUnhandledError` filter in the template's
  `test` block (it ignores only that pg-cloudflare error and needs vitest ≥ 4).

Mark `- [x] vitest-config`.

---

## Step 5 — Global test setup

Write `test/globalSetup.ts` from `test/globalSetup.ts`, adapting:

- Update the `DATABASE_URL` default string to match step 1 Q9 credentials
  and the `TEST_PG_PORT` chosen in Step 7 (default 5432).
- Remove `stripe-mock` from the `docker compose up` command if step 1 Q2 was No.
- Every `psql` call runs with `-v ON_ERROR_STOP=1` via `runPsql`, so a bad
  migration throws with the file name and psql's stderr. Keep that.
- Update the sentinel table name in the schema-check query if the project
  doesn't have a `users` table.
- Update the schema file path if it's not at `src/db/schema.sql`.
- Update the migrations directory path if it's not `src/db/migrations`. Setup
  skills write migrations to `src/db/migrations/NNN_<name>.sql`; the template
  applies them in prefix order and skips the step (via `existsSync`) while the
  directory does not exist yet.

Mark `- [x] global-test-setup`.

---

## Step 6 — Test helpers

Write `test/helpers/db.ts` from `test/helpers/db.ts`, adapting:

- Update `DATABASE_URL` default to match step 1 Q9 credentials and the
  `TEST_PG_PORT` chosen in Step 7 (default 5432).
- `truncateAll()` discovers tables from `pg_tables` — no list to maintain.
  Add reference/seed tables that must survive to `TRUNCATE_EXCLUDE`.
- Update `createUser` columns to match the actual users table:
  - Remove `linkedin_id` if not using LinkedIn auth (`auth-setup` not run
    or LinkedIn not chosen).
  - Add any project-specific user columns that tests will need.
- `db.ts` is core only (`BASE_URL`, `query`, `truncateAll`, `createUser`) and
  imports no auth or payments output, so it compiles before those skills run.
  If `auth-setup` / `payments-setup` have been or will be run, they copy
  `fixtures_auth.ts` / `fixtures_payments.ts` themselves — do not copy them
  here.
- Add any additional fixture builders needed for the project's domain entities.

Mark `- [x] test-helpers`.

---

## Step 7 — Docker Compose

If step 1 Q1 was Yes (PostgreSQL), write `docker-compose.yml` at the project
root from `docker/docker-compose.yml`, adapting:

- Update `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` to match step 1 Q9.
- Update the healthcheck command to use those same credentials.
- Remove the `stripe-mock` service if step 1 Q2 was No.

**Host ports:** the template publishes Postgres and stripe-mock on
`${TEST_PG_PORT:-5432}` and `${TEST_STRIPE_MOCK_PORT:-12111}` rather than
hardcoded host ports, so this stack doesn't collide with another project's
containers on the same machine. `test/globalSetup.ts`, `test/helpers/db.ts`
and `vitest.config.ts` all derive their default `DATABASE_URL` /
`STRIPE_BASE_URL` from these same two variables — set `TEST_PG_PORT` /
`TEST_STRIPE_MOCK_PORT` once (shell env or `.env.local`) to move every file
together. Leave the defaults as-is unless a collision is reported.

If a `docker-compose.yml` already exists, merge the new services into it
rather than replacing the file.

Mark `- [x] docker-compose`.

---

## Step 7b — Foundation verify

Gating checks for the foundation phase (they need no live credentials):

1. `npx tsc --noEmit` — fix type errors before proceeding.
2. `docker compose config -q` — the compose file parses (skip if Q1 was No).
3. With the stack up (`docker compose up -d --wait postgres`), probe
   Postgres with the same URL the tests use:
   `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -c 'SELECT 1'`.

Failure policy: stop and report the full error. If Docker or `psql` is not
available, record the check under `Not run:` with the command and reason in
the summary; do not mark it passed. Mark `- [x] foundation-verify`.

---

## Step 8 — ESLint

Write `eslint.config.mjs` at the project root from `config/eslint.config.mjs`,
adapting:

- Remove the `react-hooks` block if the project has no React frontend (no
  `ui/` directory or no `.tsx` files).
- Update the `files` glob in the react-hooks block to match the actual
  frontend source directory.
- Add any additional `ignores` for generated directories.

If an `eslint.config.*` file already exists, merge the rules rather than
replacing the file.

Mark `- [x] eslint`.

---

## Step 9 — Prettier and pre-commit hooks

Create `.prettierrc`, run `npx husky init`, write `.husky/pre-commit`, and add
the `lint-staged` config, all as given in `references/tooling-config.md`
(Step 9). If the project already has a Prettier config, leave it unchanged.

Mark `- [x] prettier-and-husky`.

---

## Step 10 — package.json scripts

Merge the `scripts` block in `references/tooling-config.md` (Step 10) into
`package.json`, keeping existing scripts, and apply its ADAPT notes.

Mark `- [x] package-json-scripts`.

---

## Step 11 — GitHub Actions CI workflow

Write `.github/workflows/ci.yml` from `github/ci.yml`. This skill owns that
file, including the `i18n-audit` job; other setup skills write their own
workflow files (compliance-setup writes `sbom.yml`) and never edit `ci.yml`.
If a `ci.yml` already exists, merge the jobs into it. Keep the `Install npm 12`
step in every job that runs `npm ci` (npm 11 crashes on this dependency tree).
Adapt:

- Update all `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` values
  (appear in multiple places) to match step 1 Q9.
- Update the `DATABASE_URL` strings in the workflow to match.
- Remove the `stripe-mock` service block if step 1 Q2 was No.
- Remove the `STRIPE_BASE_URL` env var from the test step if step 1 Q2 was No.
- Keep the `COVERAGE_ENFORCE: ${{ vars.COVERAGE_ENFORCE }}` env line; both
  `psql` invocations keep `-v ON_ERROR_STOP=1`.
- Remove the `i18n-audit` job if step 1 Q6 was No.
- Remove the `python-tests` job if step 1 Q5 was No. If Yes, update:
  - `working-directory` to the Python service path.
  - The pytest command if the test file names differ.

Mark `- [x] github-actions-ci`.

---

## Step 12 — First test file (bootstrap)

To avoid the CI workflow failing immediately with "no test files found",
write the minimal first integration test from `test/health.test.ts` to
`test/health.test.ts` in the project. It imports `exports` from
`cloudflare:workers` and calls `exports.default.fetch()`.

ADAPT: update the route if `/health` is named differently. If the project
has no health endpoint, write a simple test that verifies the Worker starts
(e.g. `GET /` returns any response).

Mark `- [x] bootstrap-test-file`.

---

## Step 13 — Verify

**Failure policy: if any verify check fails, stop immediately and report the
full error output. Do not continue to the next check or attempt a commit.
The user must resolve the issue and re-run (Step 0 will resume from the last
completed step).**

Gating checks (no live credentials needed):

0. Run `npx tsc --noEmit` — fix any type errors before proceeding.
1. `npm run lint` — confirm no ESLint errors.
2. `npm run format:check` — confirm no Prettier violations.
3. `npx vitest run test/health.test.ts` (plus any other test files this run
   wrote) — confirm vitest finds the file, runs it, and passes. `npm run test`
   runs lint first and then the whole suite.
4. `npm run test:coverage` — confirm the coverage report generates. Coverage
   below the 90% target is reported (list files needing tests), not a
   failure: thresholds are off unless `COVERAGE_ENFORCE=1`.
5. Offer to commit the changes.

Mark `- [x] verify`.

## Manual checks after secrets are set

- Push only with explicit user approval, then confirm the CI workflow
  triggers and passes (repo variables such as `COVERAGE_ENFORCE` live in
  GitHub settings).

---

## Summary output

Print the template in `references/completion-output.md`, filling the
`Checks run:` and `Not run:` lines from the verify steps that ran.

---

## Cleanup

Delete `.testing-setup-progress.md` per the progress protocol.

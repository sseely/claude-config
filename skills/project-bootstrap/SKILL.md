---
name: project-bootstrap
description: Meta-skill that layers production concerns (testing, i18n, auth, payments, compliance, analytics) onto an existing Cloudflare Workers + Neon + React/Vite prototype by collecting all inputs upfront and executing the selected sub-skills in dependency order.
user-invocable: true
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
disable-model-invocation: true
---

Model routing: Sonnet for implementation steps; WebFetch verification steps need no routing.

# /project-bootstrap

Meta-skill that layers production concerns onto an existing
Cloudflare Workers + Neon PostgreSQL + React/Vite project. Asks which skills
to run, then executes them in the correct dependency order.

Philosophy: **idea → prototype → productify**. Run this after you have a
working prototype and want to add production infrastructure in one swoop.

---

## Step 0 — Resume check

Read `~/.claude/skills/_shared/progress-protocol.md` and run its resume
check now for progress file `.bootstrap-progress.md`. On resume, skip Step 4
(inputs); jump to the first unchecked id in `## Steps`. Skill selection and
order (Steps 2–3) are already recorded as that checklist, so they are not
repeated. Then run Step 5 for the unchecked ids only, in order. If no
progress file exists, continue to Step 1. Follow the protocol's step
execution policy.


---

## Step 1 — Orient to the project

Before asking any questions, read:
1. `CLAUDE.md` (if present) — understand the product and any existing setup
2. `package.json` (root and `ui/` if separate) — identify installed deps
3. `wrangler.toml` — identify existing env vars and bindings
4. The DB schema file (e.g. `src/db/schema.sql`) if present — check for
   existing tables

Use this to pre-answer which skills are already applied (e.g. a `users` table
with `linkedin_id` means auth-setup is already done).

### Base-prototype contract: `src/db/client.ts`

Every backend template imports `createDbClient` and `DbClient` from
`../db/client`, so the prototype must provide `src/db/client.ts`. Check that
it exists. If it is missing, stop and tell the user; no sub-skill supplies it.
Check that it matches this interface, and report any gap before Step 2:

- `createDbClient(env)` is **synchronous**. Callers never `await` it.
- `DbClient` exposes `query` with the signature the templates already use
  (read it from an existing template, e.g.
  `~/.claude/skills/auth-setup/backend/routes_auth.ts`).
- `DbClient` also exposes
  `transaction<T>(fn: (tx: DbClient) => Promise<T>): Promise<T>`. It runs
  `fn` on one pinned connection, issues `BEGIN` before and `COMMIT` after
  (`ROLLBACK` if `fn` throws), and releases the connection. Multi-statement
  work such as compliance's SBOM `BEGIN … FOR UPDATE … COMMIT` must go through
  `transaction`, never through separate `query` calls: on a pooled or HTTP
  driver those can land on different connections and silently lose the lock.

---

## Step 2 — Skill selection

Present this menu and ask the user to select which skills to layer in.
Mark any that appear already applied based on step 1.

```
Which production skills do you want to add?

  [ ] testing-setup     — Vitest + Workers plugin (@cloudflare/vitest-plugin), Istanbul coverage, ESLint, Prettier, husky, CI workflow
  [ ] i18n-setup        — i18next, 18 locales, Claude-powered translate script
  [ ] auth-setup        — OAuth (LinkedIn / Google / Microsoft), KV sessions
  [ ] payments-setup    — Stripe Checkout, session packs, coupon system
  [ ] compliance-setup  — GDPR consent, data export, SBOM, Termly policy pages
  [ ] analytics-setup   — PostHog event plan + instrumentation (backend + frontend)
```

Accept any combination. The user may type numbers, names, or "all".

---

## Step 3 — Dependency check and ordering

Apply these dependency rules regardless of what the user selected:

| Skill              | Requires                                              |
|--------------------|-------------------------------------------------------|
| `testing-setup`    | nothing; runs in two phases — foundation first (so later skills' "Write tests" step finds `test/helpers/db.ts`), ci-coverage last (so CI sees the final project state) |
| `auth-setup`       | nothing                                                |
| `i18n-setup`       | `auth-setup` for Steps 8/8b (needs the `users` table, `/api/me`, `src/types.ts` and the auth middleware); everything else needs nothing |
| `payments-setup`   | `auth-setup` (needs User + sessions)                   |
| `compliance-setup` | `auth-setup` (needs User row), optionally `i18n-setup` |
| `analytics-setup`  | optionally `auth-setup` (for identify), `compliance-setup` (for consent gate), `payments-setup` (for payment events) |

If the user selected `payments-setup` without `auth-setup`, and auth is not
already set up in the project, warn:

> `payments-setup` requires `auth-setup` because it needs the User model and
> session middleware. I'll add `auth-setup` to the list.

Do not silently add it — tell the user and let them confirm.

Execution order when multiple skills are selected:
1. `testing-setup` (foundation) — vitest config, `globalSetup.ts`,
   `test/helpers/db.ts`, docker-compose. Runs first so every later skill's
   "Write tests" step finds `test/helpers/db.ts`.
2. `auth-setup` (users table and session middleware)
3. `i18n-setup` (after auth: its Steps 8/8b need auth's outputs; sets up
   namespace infra before compliance)
4. `payments-setup` (depends on User)
5. `compliance-setup` (depends on User, benefits from i18n namespaces)
6. `analytics-setup` (needs to know which other skills are in place to plan events and consent gating correctly)
7. `testing-setup` (ci-coverage) — ESLint, Prettier/husky, scripts, CI
   workflow, bootstrap test, verify. Runs last so the CI workflow sees the
   final project state (Stripe / KV / i18n present).

If `testing-setup` is not selected, skip items 1 and 7; later skills skip their
test step with a note (they require `test/helpers/db.ts`).

---

## Step 4 — Gather all inputs upfront

Before executing any skill, collect all inputs for all selected skills in a
single conversation turn. List the questions grouped by skill so the user can
answer everything at once.

Reference each skill's "Step 1 — Gather inputs" section for the exact
questions. Do not repeat questions that have the same answer across skills
(e.g. `APP_URL` is asked once, used by multiple skills).

`analytics-setup` Step 3 stops for the user to approve the event plan, and
that plan can only be written once the other skills are in place. Tell the user
now that the run will pause once for this approval. If they want an unattended
run, record `analytics_event_plan: pre-approved` under Inputs; the plan is
then produced without pausing and printed in the final summary for review.

After the user answers all questions, write `.bootstrap-progress.md` in the
working directory before running any sub-skill:

```
# Bootstrap Progress
repo_root: <output of git rev-parse --show-toplevel, else pwd>
started: <ISO 8601 timestamp>
collected_inputs: true

## Inputs
<record each collected input as a key: value line>

## Steps
- [ ] testing-setup:foundation
- [ ] auth-setup
- [ ] i18n-setup
- [ ] payments-setup
- [ ] compliance-setup
- [ ] analytics-setup
- [ ] testing-setup:ci-coverage
```

Include only the sub-skills the user selected, in this exact order — it is the
execution order from Step 3. The two `testing-setup` entries are present
together or not at all. Each line's text is that step's id. Create the file
with Write, not a shell heredoc.

---

## Step 5 — Execute skills in order

Run each selected skill in sequence, completing one fully before starting the
next. For each skill:

1. Announce: `## Running /skill-name`
2. Execute all steps of that skill's SKILL.md using the inputs collected
   in Step 4 (see "Subagent contract" below).
3. Run that skill's gating verify (see "Verify gate" below). **If it fails,
   stop immediately and report the failure in full. Do not continue to the
   next sub-skill. The user must resolve the issue and resume (Step 0 will
   pick up from this sub-skill on the next run).**
4. On success: update `.bootstrap-progress.md` to mark that id `[x]`.
5. Keep that skill's Summary/Next-steps block for Step 6 and output its
   `Checks run:` / `Not run:` lines before moving to the next.

Sub-skills are invoked with their collected inputs (never re-asked).
`testing-setup` is invoked twice: once with `foundation` (item 1) and once
with `ci` (item 7). Each sub-skill follows its own progress protocol;
`.bootstrap-progress.md` is the authority on which sub-skill runs next. If a
sub-skill progress file exists (e.g. `.testing-setup-progress.md`) but the
bootstrap file shows that sub-skill done, delete the sub-skill file and
continue. The testing-setup progress file legitimately persists between its
two phases while `testing-setup:foundation` is `[x]` and
`testing-setup:ci-coverage` is `[ ]`.

Do not interleave steps from different skills.

### Verify gate

A sub-skill's gating verify is `npx tsc --noEmit` plus
`npx vitest run <that skill's test files>`. Both must pass before its id is
marked `[x]`. Checks that need live credentials (OAuth, Stripe, PostHog,
SendGrid) are never gating: bootstrap defers every secret, so they belong
under `## Manual checks after secrets are set` in that skill's summary.

The `testing-setup:foundation` gate has no test files yet, so it is instead:
`npx tsc --noEmit`, `docker compose config`, and a psql probe against the
local test database (`psql "<local test DB URL>" -c 'select 1'` after
`docker compose up -d --wait postgres`).

A check that cannot run (missing tool, Docker down) is reported under
`Not run:` with the reason; it never passes silently, and the orchestrator
does not substitute a different check without saying so.

### Subagent contract

Run each sub-skill in one Sonnet subagent, one at a time (the order is
sequential, so never in parallel). Brief it with:

- **Inputs:** the `## Inputs` block from `.bootstrap-progress.md`, plus the
  path of the sub-skill's SKILL.md. It must not re-ask any answer.
- **Write-set:** only the files that sub-skill's SKILL.md writes, plus its own
  progress file. If it needs any other file, it stops and reports the path.
- **Verify:** the Verify gate above for that sub-skill, with the exact test
  files it wrote. It returns the commands run and their results.

The orchestrator (this session) re-runs the gating verify itself, whatever
the subagent reported, before marking the id `[x]`. The subagent's own
success claim is not evidence.

`analytics-setup` Step 3 needs the user's approval of the event plan. The
subagent runs Steps 1–3 and returns the plan; the orchestrator presents it
and pauses for approval, then starts the continuation with the approved plan
recorded under `## Approved event plan`. If Step 4 recorded
`analytics_event_plan: pre-approved`, skip the pause.

---

## Step 6 — Final summary

After all skills complete, output a consolidated summary: a
`## project-bootstrap complete` heading, then the concatenation of each run
sub-skill's Summary/Next-steps block in execution order. Do not restate or
hand-write the secrets, webhook events, or dashboard registrations; each
sub-skill's block is the single source for its own items, so the summary
cannot drift from them.

Then add two aggregated sections:

- `Checks run:` and `Not run:` — the union of every sub-skill's lines, with
  the reason for each skipped check.
- `Manual checks after secrets are set:` — the union of every sub-skill's
  list of live-credential checks.

Tailor the summary to the skills that were run; an unselected skill
contributes nothing.

---

## Cleanup

Delete `.bootstrap-progress.md` per the progress protocol.

# Self-improve Phase 2 — Agent E2: scaffolding skills (2026-11-30)

Scope: `skills/project-bootstrap`, `skills/*-setup` (analytics, auth, compliance, i18n,
payments, powerpoint-addin, testing), `skills/brand-knowvah` (SKILL.md + both references),
`skills/_shared` (progress-protocol.md, templates/logger.ts). `git check-ignore`: no
in-scope directory ignored; `brand-knowvah/.gitignore` covers its `.mcp.json`, `.serena/`,
`.agent-notes/` (prior Suggestion resolved). Read-only audit; templates sampled where a
SKILL.md step depends on them.

Evidence sources beyond the skill files:
- Prior run `.agent-notes/self-improve-2026-10-08-phase2-E2.md`; fixes T30-T39 (2026-10-09).
- **scaffold-smoke D15 result, recovered from the kept project** `~/temp/scaffold-smoke/`
  (run with `SCAFFOLD_SMOKE_KEEP=1`, finished 2026-10-09 20:11): see Cross-skill X1.
- Smoke agent notes `~/temp/scaffold-smoke/.agent-notes/bootstrap-smoke-2026-10.md`
  (8 template defects; none applied — the only commit touching scope after T39/13a545c
  is 729d530, a hooks change).
- `npm view` 2026-11-30: stripe 23.2.0, posthog-js 1.456.2, vitest 5.1.2,
  @vitest/coverage-istanbul 5.1.2, @cloudflare/vitest-plugin 1.10.1 (peer vitest
  `^4.1.0 || ^5.0.0`), i18next 27.2.10, react-i18next 18.0.3, @anthropic-ai/sdk 1.15.0,
  tsx 4.23.15.

Dimension notes common to all nine: research (dim 3) strong — every setup skill except
brand's React path has a WebFetch doc-verification step; operational readiness (dim 8)
present in 8/9; parallelism (dim 6) correctly sequential (sub-skills share
`src/types.ts`, `src/index.ts`, the users table); no skill spawns subagents, but the
bootstrap's actual run did (dim 5, see project-bootstrap).

Prior findings verified FIXED (not re-reported): bootstrap progress order, testing
helper/order contradiction (phase split), stale "Workers pool" text, bootstrap/compliance
allowed-tools, OAuth state binding + PKCE, auth JWT/refresh readiness drift, duplicate
Response gotcha, Stripe `payment_status` guard, Stripe timeout/retries, buy idempotency key,
stale @ts-expect-error note, analytics hook-in-module (bridge), POSTHOG_API_KEY out of
vars, PostHog timeout + logger, consent withdrawal (syncConsent), dangling README ref,
compliance secrets-in-vars + `R2_SECRET_ACCESS_KEY`, footer-key single owner, IRREVERSIBLE
rendering, translate model/SDK retry/timeout, vitest-5 cap, CI-red-on-first-push
(`COVERAGE_ENFORCE`), globalSetup silent migration failure (`ON_ERROR_STOP`), cert install
user-run, `VITE_PID` init, Windows sideload docs, brand translate script name, policy
links, Tailwind v4, brand split, shared progress protocol, shared logger.

---

## project-bootstrap (211 lines)

**Strengths**: two-phase testing-setup placement solves the helper-ordering defect;
explicit dependency table; single input turn; bootstrap file is the declared authority over
sub-skill progress files (Step 5, :158-166); fail-stop per sub-skill. The smoke run
completed end to end (60 turns, $15.73, 44 min).

**Gaps**
- [Warning, 85] SKILL.md:87-95 — order puts `i18n-setup` (2) before `auth-setup` (3), but
  i18n Step 8 (i18n-setup/SKILL.md:202-228) needs the users table, `/api/me`, `src/types.ts`
  and auth middleware, all created by auth-setup. Smoke agent had to improvise ("auth owns
  `src/db/schema.sql`; i18n writes an idempotent ALTER migration + minimal types").
  Fix: either move i18n after auth, or state in Step 3 that i18n's server-persistence
  step (8/8b) is deferred until auth-setup is `[x]`.
- [Warning, 85] SKILL.md:176-202 — final-summary template has drifted from the
  sub-skills: Stripe webhook line (:200) lists only `checkout.session.completed`, while
  payments-setup/SKILL.md:369-373 says all three `checkout.session.*` events are required
  ("An endpoint missing it never credits them"); no analytics-setup line; secrets omit
  `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `POSTHOG_API_KEY`, Google/Microsoft creds,
  and the ANTHROPIC_API_KEY translate rerun. Fix: replace the literal list with "concatenate
  each sub-skill's Summary/Next-steps block", removing the duplicated copy.
- [Warning, 80] SKILL.md:32-42 — the base-prototype contract is undocumented: every backend
  template imports `createDbClient`/`DbClient` from `../db/client`, globalSetup needs
  `src/db/schema.sql`, routes need a `src/index.ts` router. Only compliance-setup asks
  (compliance-setup/SKILL.md:44-48) — and it runs 5th. scaffold-smoke.sh:187-213 supplies
  the client itself, so the smoke never tests this. Fix: Step 1 checks for these files and
  states the required `DbClient` interface (incl. a transaction method — see compliance).
- [Warning, 75] SKILL.md:151-154 vs auth-setup/SKILL.md:447-454, payments-setup:430-444,
  analytics-setup:412-420 — bootstrap fail-stops on each sub-skill's verify step, but those
  steps require live OAuth/Stripe/PostHog credentials that bootstrap defers to "Remaining
  manual steps" (:188-196). As written the run must halt or the agent silently substitutes
  checks (the smoke agent substituted test runs). Fix: see Cross-skill X3.
- [Suggestion, 75] SKILL.md:143-168 (dim 5) — no subagent contract, yet the smoke run spawned
  7 general-purpose Sonnet subagents ("as the skill specifies" — it only has the line-9
  routing sentence) and re-ran each phase's checks itself. That pattern worked; write it
  down: one fresh Sonnet subagent per sub-skill with the `## Inputs` block, sub-skill path,
  phase arg, write-set, and verify command; orchestrator re-runs verify before marking `[x]`.
- [Suggestion, 70] SKILL.md:105-113, 143-158 — analytics-setup Step 3 blocks on "explicit
  approval of the event plan" mid-run; bootstrap's "all inputs upfront" never mentions it
  and a headless run cannot answer. State: bootstrap pauses for the plan, or pre-collects
  Q4/Q5 and auto-approves with the plan recorded in the progress file.
- [Suggestion, 70] SKILL.md:127 — progress file uses `## Sub-skills`; the shared protocol
  it delegates to finds "the first checkbox in `## Steps`" (_shared/progress-protocol.md:18,44).
  Rename to `## Steps` or make the protocol section-name-agnostic.

**Priority**: High (ordering + base-contract gaps break real-project runs; summary drift
loses delayed payments).
**Recommendation**: reorder/defer i18n Step 8; document the prototype contract; derive the
summary from sub-skills; codify the subagent-per-sub-skill pattern.
**Verdict leaning**: KEEP.

---

## testing-setup (472 lines + 9 templates)

**Strengths**: dynamic exact-version selection with peer checks (:158-168); conditional
thresholds; `runPsql` with `ON_ERROR_STOP` and credential-free error text
(test/globalSetup.ts:22-47); table-discovering `truncateAll`; port variables; foundation/ci
phase split cleanly documented (:20-33).

**Gaps**
- [Warning, 85] SKILL.md:372-388 — Step 11 "Write `.github/workflows/ci.yml`" has no
  merge-if-exists clause (unlike Steps 7/8), and it runs last in bootstrap; compliance-setup
  Step 6 (compliance-setup/SKILL.md:363-378) runs earlier and "merges" SBOM + i18n-audit jobs
  into a ci.yml that does not exist yet — they are then overwritten. Both own an `i18n-audit`
  job (github/ci.yml:79-100 vs compliance-setup/github/workflow_i18n_audit.yml:5): a duplicate
  YAML key when merged. Smoke agent worked around it with separate `sbom.yml`/`i18n-audit.yml`.
  Fix: testing-setup owns `ci.yml` (incl. i18n-audit); compliance writes
  `.github/workflows/sbom.yml` as its own file and drops workflow_i18n_audit.yml.
- [Warning, 80] SKILL.md:25-28 — the foundation phase has no verify step (Step 13 belongs to
  ci-coverage), yet bootstrap :151 runs "that skill's verify step" after foundation. Fix: add
  a foundation verify: `npx tsc --noEmit` (helpers + vitest.config), `docker compose config`,
  and a psql probe of `DATABASE_URL`.
- [Suggestion, 80] test/helpers/db.ts:80 — default `test-…@example.com` collides with
  payments-setup's admin-domain trigger (payments-setup/SKILL.md:42-44; smoke made every test
  user an admin). Use the reserved `@users.test`.
- [Suggestion, 80] SKILL.md:397-411 and 7 test templates (auth, payments, compliance) — `SELF`
  and `env` from `cloudflare:test` are `@deprecated` in @cloudflare/vitest-plugin 1.4.0
  (`types/cloudflare-test.d.ts:3,11`: use `env`/`exports` from `cloudflare:workers`). Migrate
  before removal.
- [Suggestion, 65] test/globalSetup.ts:84 — `readdirSync(migrationsDir)` throws ENOENT when
  `src/db/migrations/` does not exist; foundation runs first and auth/payments never write
  there (Cross-skill X2). Guard with `existsSync`.
- [Suggestion, 60] config/vitest.config.ts — smoke needed a narrow `onUnhandledError` filter
  for pg-cloudflare "This socket has been closed." on `pool.end()` plus a pool `'error'`
  listener in the prototype client (smoke notes, mechanism Medium confidence). Ship the
  filter commented with ADAPT, or document it in Step 4.
- [Note, 45] SKILL.md:337-341 — lint-staged runs only Prettier; ESLint not in pre-commit
  (prior Note, still present).
- [Note, 55] smoke: npm 11.5.2 crashed resolving vitest 5 + plugin; ci.yml needed npm 12.2.0.
  Environment-specific; record in Step 3 as a known failure mode.

**Priority**: High (CI ownership collision, unverified foundation phase).
**Recommendation**: own ci.yml exclusively; add foundation verify; fixture domain.
**Verdict leaning**: KEEP.

---

## auth-setup (500 lines + 11 templates)

**Strengths**: login-CSRF defence specified precisely (:201-212) with reason enum and
"never the values" logging; PKCE gated on per-provider docs; tests enumerate binding cases;
readiness section now matches the implementation.

**Gaps**
- [Warning, 85] SKILL.md:121-138 — migration is applied with
  `psql "$DATABASE_URL" -f migrations/001_users_auth.sql` ("against Neon") and never written
  to `src/db/migrations/`, which is what globalSetup applies (testing-setup/test/globalSetup.ts:83).
  The test DB lacks the auth schema, and the agent runs DDL against whatever `DATABASE_URL`
  is in its shell (possibly production) with no confirmation. See Cross-skill X2.
- [Warning, 75] SKILL.md:444-454 — verify never runs the tests written in Step 14b; steps 1-7
  need real provider credentials. See X3.
- [Suggestion, 70] SKILL.md is exactly 500 lines (Anthropic's SKILL.md ceiling); every fix
  must be net-zero. Move Operational Readiness (:458-473) and the Step 14b case list to
  `references/` as payments did with i18n keys.
- [Suggestion, 60] SKILL.md:473 — rollback "no data migration is required" ignores Step 3's
  schema change (new table/columns). State the down-migration or mark additive-only.
- [Note, 80] SKILL.md:3,15 — "HMAC-signed stateless OAuth state": state is now bound to an
  HttpOnly nonce cookie (:203-212); drop "stateless".

**Priority**: Medium-High (migration location/blast radius).
**Recommendation**: write migrations into the project's migrations dir; apply via the
test harness; gate any remote apply behind explicit user approval.
**Verdict leaning**: KEEP (trim to make headroom).

---

## payments-setup (497 lines + references/i18n-keys.md + 15 templates)

**Strengths**: paid-only granting with async events, idempotency key scoped user+pack,
10 s Stripe timeout, production guard on `STRIPE_BASE_URL`, tests enumerated per branch;
readiness section covers the delayed-payment mode; reference file linked once (:335).

**Gaps**
- [Warning, 85] SKILL.md:143-150 — same migration defect as auth (applied directly to
  `$DATABASE_URL`, never written to `src/db/migrations/`); and both skills name their first
  file `001_`, so copying both into one directory sorts `001_session_packs.sql` (FK to
  `users`) before `001_users_auth.sql`. See X2.
- [Warning, 75] backend/routes_coupons.ts:122,246,346 — logs the raw coupon `code` at info
  (a bearer credential redeemable for paid credits; security.md "Never log … tokens") plus raw
  `issuedBy`/`userId`; routes_payments.ts:215 logs raw `user_id`. Fix: log `code_prefix`
  (first 4 chars) or a hash; ids per X5.
- [Warning, 70] SKILL.md:377-381 with :345-348 — local-dev recipe
  `STRIPE_BASE_URL=http://localhost:12111 npx wrangler dev` does not reach the Worker (bindings
  come from `[vars]`/`.dev.vars`, not the shell), and `ENVIRONMENT = "production"` in top-level
  `[vars]` applies to `wrangler dev` too, so `createStripeClient` (backend/routes_payments.ts:30-31)
  throws once the URL is supplied via `.dev.vars`. Fix: `.dev.vars` with
  `ENVIRONMENT=development` and `STRIPE_BASE_URL=…`, or move ENVIRONMENT to
  `[env.production.vars]`.
- [Suggestion, 60] SKILL.md:395-396 — tests go to `src/routes/*.test.ts`; auth and compliance
  use `test/routes/`. Pick one (test/) so coverage `include: src/**` never sees test files.
- [Suggestion, 60] SKILL.md:199-206 — Step 7b (logger) has no checklist id; a resume after
  `code-generation-utility` can skip it.
- [Note, 60] SKILL.md:92 — `stripe@23.0.0` (latest 23.2.0). See X7.

**Priority**: Medium. **Recommendation**: X2 migration fix; stop logging coupon codes; fix
local-dev env recipe.
**Verdict leaning**: KEEP.

---

## compliance-setup (464 lines + 24 files)

**Strengths**: only skill that writes migrations into `src/db/migrations/` with renumbering
(:101-118); asks for the `db/client` prerequisite; F047 race fixed with row lock and a real
Postgres harness; secrets handling and `.dev.vars` gitignore negation correct; honest
untested-files disclosure (:413-414).

**Gaps**
- [Warning, 85] backend/sbom_cron.ts:120 — `err.status < 500` makes SendGrid 429 terminal; the
  comment at :42 cites `rules/retry-idempotency.md`, which says "4xx errors (except 429)" fail
  immediately and "429: retry after the `Retry-After` header value". Fix: treat 429 as transient.
  Also :129 retries 5xx "indefinitely" vs the rule's "Max attempts: 3" — add an attempt
  counter column or a max-age cutoff [Suggestion, 65].
- [Warning, 80] SKILL.md:450,454 — readiness: "Data export delivery rate: % of export requests
  where R2 URL is returned within 60s" and "R2 presigned URL generation fails → export hangs";
  export returns an inline JSON attachment (backend/routes_me.ts:95-114); R2 is used only for
  the deletion backup and SBOM. Replace with export 5xx rate / payload build latency, and an
  R2 backup-write failure mode.
- [Warning, 75] backend/routes_sbom.ts:55-86 — `BEGIN … FOR UPDATE … COMMIT` issued as separate
  `DbClient.query` calls. Correct only if the client pins one connection (true for the smoke
  prototype's fresh `pg.Pool`, scaffold-smoke.sh:204-212, by sequencing luck); with a Neon HTTP
  driver or a shared pool the statements land on different connections and the F047 race
  returns silently. Fix: require `DbClient.transaction(fn)` in the prototype contract
  (project-bootstrap gap) and use it here.
- [Warning, 80] logging: routes_me.ts:173,210,269 log raw `userId`; services_audit.ts:58 raw
  `targetId`; SKILL.md:199 itself demands "hashed user ID"; routes_sbom.ts:43 truncates.
  See X5.
- [Suggestion, 75] SKILL.md:105 "Do not modify the SQL" vs :112 ADAPT; migrations/002_user_feedback.sql:6
  hard-codes FK to the source product's `polls` table. Make the FK optional (commented) and
  drop the "do not modify" sentence.
- [Suggestion, 70] SKILL.md:411 — "call a data endpoint without consent cookie": consent is
  the `terms_accepted_at` column surfaced as `consent_required` (:334-335), not a cookie. The
  smoke agent's improvised consent test is the gate's one failure (X1). Ship a template test
  for the consent gate instead of a one-line instruction.
- [Suggestion, 80] SKILL.md:413-414 — `sbom_cron.ts`, `services_audit.ts` and the Step 3f
  hard-delete (prose only, :190-206) are untested; smoke coverage 87.9% lines / 77.4% branches
  / 87.2% functions with sbom_cron ~8%, so `COVERAGE_ENFORCE=1` fails CI on a fresh scaffold.
  Ship `sbom_cron.test.ts` (classification + mark paths are pure-ish) and template the 3f block.
- [Suggestion, 65] SKILL.md:350 — the agent hand-translates every new key into every locale
  inline; i18n-setup's translate script (and brand's Step 15) is the cheaper path. Add English
  keys, then `cd ui && npm run translate`.
- [Note, 50] SKILL.md:6 — only setup skill without WebSearch in allowed-tools.

**Priority**: Medium-High. **Recommendation**: fix 429 classification, readiness drift,
transaction contract; own `sbom.yml` (see testing-setup).
**Verdict leaning**: KEEP.

---

## analytics-setup (472 lines + 9 templates)

**Strengths**: research-then-approve event plan (Step 3) with resume reuse of the approved
plan (:26, :62-63); pure bridge + consent_sync with tests; required consent parameter on
`captureEvent`; event-constant rule (:236-237).

**Gaps**
- [Warning, 85] SKILL.md:246-247 vs :252 — first bullet says, when compliance-setup was not
  run, "replace the Termly consent block with a direct `init()` call"; the third says
  "Replace the no-Termly block with `applyConsent(true);` (not `init()`)", matching the
  template (frontend/AnalyticsContext.tsx:71-73). Direct `init()` leaves `granted.current`
  false, so `capture`/`identify` silently no-op forever. Delete the first instruction.
- [Suggestion, 75] SKILL.md:405 — "Identify test: call login endpoint — assert `identify()`
  fires": identify is browser posthog-js and testing-setup has no jsdom project
  (testing-setup/SKILL.md:210-212). Replace with a unit test of the identify effect or drop.
- [Suggestion, 70] SKILL.md:327-328 — "the `.catch(() => {})` in the service handles this
  safely": stale (services_analytics.ts:70 logs) and names a pattern error-handling.md forbids.
  Delete the sentence.
- [Suggestion, 65] frontend/AnalyticsContext.tsx:84-88 — polls for `window.Termly` every
  200 ms with no cap; an ad-blocked Termly script polls for the page's lifetime. Cap (e.g. 50
  attempts) and stay opted out.
- [Suggestion, 65] SKILL.md:198-203 — "Frontend only" but `npm install posthog-js@…` runs in
  the repo root; use `npm --prefix ui install`. Same in brand react-app-path.md:72-81.
- [Suggestion, 65] SKILL.md:114-165 — the event plan is the family's one judgment step
  and still carries only the uniform Sonnet line (prior recommendation unadopted). Add
  "Step 3: orchestrator model / effort high; Steps 4-14: Sonnet".
- [Suggestion, 60] SKILL.md:347-351 — `api_error` sends `path: url` (full URL with query
  string) to a third party; send `new URL(url, location.origin).pathname`.
- [Note, 60] SKILL.md:200 — `posthog-js@1.438.7` (latest 1.456.2). See X7.

**Priority**: Medium (contradiction silently disables analytics without compliance).
**Recommendation**: delete the stale init()/catch sentences; cap the poll.
**Verdict leaning**: KEEP.

---

## i18n-setup (364 lines + 12 files)

**Strengths**: isomorphic `SUPPORTED_LANGUAGES`; `check-namespaces.ts` fitness function;
graceful skip without `ANTHROPIC_API_KEY` leaving the step resumable; route test asserts the
persisted value.

**Gaps**
- [Warning, 85] SKILL.md:202-228 — Step 8 needs auth artifacts but runs before auth-setup in
  bootstrap (see project-bootstrap). The migration target is also unspecified ("database
  schema / next migration", :212) — see X2.
- [Suggestion, 90] SKILL.md:89-90 — pins `i18next@26.4.2` (latest 27.2.10),
  `react-i18next@17.0.16` (18.0.3), `@anthropic-ai/sdk@0.133.0` (1.15.0): three majors behind
  seven weeks after the T36 refresh. See X7.
- [Suggestion, 70] SKILL.md:19 — "skip Steps 1–2": Step 2 is the checklisted
  `install-dependencies`, and Step 1b has no checkbox, so a resume skips the docs check.
  See X8.
- [Note, 45] SKILL.md:101,284,312 — locale counts hard-coded (prior Note, still present).

**Priority**: Medium. **Recommendation**: resolve ordering; adopt X7 for pins.
**Verdict leaning**: KEEP.

---

## powerpoint-addin-setup (364 lines + 7 templates)

**Strengths**: all prior items fixed (cert install user-run with read-only verify, guarded
`VITE_PID`, Windows sideload sourced from MS Learn); trimmed 414 → 364; troubleshooting
section practical.

**Gaps**
- [Suggestion, 75] SKILL.md:299-311 — no manifest validation, yet readiness SLI (:319) is
  "manifest passes the current schema at generation (target 100%)". Add
  `npx office-addin-manifest validate ui/addin/manifest.xml` to Step 12.
- [Suggestion, 70] SKILL.md:25 — "skip Steps 1–2" skips checklisted `install-dependencies`;
  1b unchecklisted. See X8.
- [Note, 50] SKILL.md:76-86 — XML manifest only; the XML-vs-unified decision is still not
  recorded (prior Suggestion, downgraded).

**Priority**: Low. **Recommendation**: add manifest validate.
**Verdict leaning**: KEEP.

---

## brand-knowvah (47-line router + react-app-path.md 395 + vitepress-docs-site.md 245)

**Strengths**: router split done (481 → 47); docs path has executable Playwright assertions
and lockfile-integrity guidance; Tailwind v4 instructions correct; footer keys referenced,
not redefined; Layout policy-link removal fixed.

**Gaps**
- [Warning, 80] references/react-app-path.md:358 lists "`ThemeContext` `localStorage` read
  throws (private browsing) → provider crashes on mount" as a failure mode, but
  ui/ThemeContext.tsx:43,49,55,104-119 call `localStorage` unguarded. Ship a
  `safeGet/safeSet` try/catch helper in the template; the readiness line then becomes true.
- [Suggestion, 70] SKILL.md:28 — router resume says skip Steps 1–2 and jump to the first
  unchecked step, but the step ids live in the path reference, which only Step 1 (skipped)
  tells the agent to read, and the Q0 answer is not required in `## Inputs`. Record
  `project_type:` in Inputs; on resume read the matching reference first.
- [Suggestion, 75] references/react-app-path.md:88-93 — "Copy `ui/index.css`" vs "If
  `ui/src/index.css` already exists, replace it"; summary (:375) and main.tsx import (:250)
  mean `ui/src/index.css`. Name one target.
- [Suggestion, 55] references/vitepress-docs-site.md:196 — "Open a PR" as a verify step; the
  user's rules allow commits/PRs only on request. Make it "offer to open a PR".
- [Note, 60] react-app-path.md:369, vitepress-docs-site.md:215 — summary header says
  "knowvah-brand complete" (skill is brand-knowvah).
- [Note, 50] vitepress-docs-site.md:168-191 — D6.3 assumes `@playwright/test` is installed.

**Priority**: Low-Medium. **Recommendation**: guard localStorage; record project type.
**Verdict leaning**: KEEP.

---

## _shared (progress-protocol.md 66 lines, templates/logger.ts 59 + test 83)

**Strengths**: protocol removed ~250 duplicated lines; stale-file guard; explicit cleanup
rationale. Logger: W3C traceparent → cf-ray → UUID trace id, no query string in `path`,
child loggers, tests.

**Gaps**
- [Warning, 80] logger follow-up from `.agent-notes/scaffold-logger-2026-10.md` / decision
  journal T39 ("Raw internal ids … still logged") is **unaddressed**. See X5.
- [Suggestion, 70] progress-protocol.md:44-49 — "do not skip unchecked verification steps"
  cannot protect steps that have no checkbox (testing/i18n/powerpoint Step 1b, payments 7b).
  Add: "every step, including doc-verification steps, has a checklist id".
- [Suggestion, 70] progress-protocol.md:51-56 — add "write files with Write/Edit, never shell
  heredocs": smoke agents wrote payments/compliance/analytics files via shell, so the
  PostToolUse complexity hook never ran on them (bootstrap-stdout.log "Complexity hook skipped").
- [Suggestion, 55] progress-protocol.md:11,34 — `repo_root` requires git; in a non-git
  directory `git rev-parse` fails, the file is "missing" a valid root and is discarded every
  run. Say: require `git init` first, or store `pwd` when not a repo.

**Priority**: Medium (logger follow-up). **Verdict leaning**: KEEP.

---

## Cross-skill patterns

- **X1 [Warning, 95] D15 scaffold-smoke gate result was FAIL and was never recorded.**
  `~/temp/scaffold-smoke/`: bootstrap-stdout.log `"subtype":"success"` (agent claimed "153
  tests pass"); tsc.log empty (pass); vitest.log "Test Files 1 failed | 15 passed; Tests 1
  failed | 152 passed" — `test/routes/me.test.ts > consent gate > requires consent again
  after the accepted version is bumped` timed out (152 s), alongside an `audit_logs_actor_id_fkey`
  violation logged by a `waitUntil` audit write (likely racing `truncateAll`; mechanism
  unconfirmed). Per scaffold-smoke.sh:11-12 that is exit 1. The bootstrap's own pass vs the
  gate's fail on the same tree suggests a flaky or hanging test. The decision journal's last
  row says "Batch 6 held until the D15 gate reports". Fix: record the result in
  `plans/code-review-tasks-2026-10-08/decision-journal.md`, triage the 8 smoke observations
  into tasks, re-run the gate after fixes.
- **X2 [Warning, 85] Migration location has no owner.** compliance writes
  `src/db/migrations/NNN_*` (compliance-setup/SKILL.md:101-118); auth (:121-138) and payments
  (:143-150) apply files directly to `$DATABASE_URL`; i18n (:212) says "schema / next
  migration"; globalSetup reads `src/db/migrations` (testing-setup/test/globalSetup.ts:83).
  Consequences: test DB missing auth/payments tables unless the agent improvises (the smoke
  agent moved users into schema.sql); FK-ordering collision on `001_` prefixes; remote DDL
  by the agent without confirmation. Fix: one rule in the shared protocol — "write each
  migration to `src/db/migrations/` with the next free prefix (compliance's procedure); never
  apply to a remote DB without explicit user approval; the test harness applies them".
- **X3 [Warning, 75] Verify steps don't gate on the tests the skill just wrote, and depend on
  live credentials.** auth :444-454, payments :427-444, analytics :409-420 run `tsc` then
  manual live flows; none runs its `write-tests` output. Fix: gating verify = `tsc --noEmit`
  + `npx vitest run <the skill's test files>`; move live-flow checks to a
  "Manual checks after secrets are set" list in the summary.
- **X4 [Warning, 85] CI workflow ownership collision** (testing-setup Step 11 vs
  compliance-setup Step 6) — detailed under testing-setup.
- **X5 [Warning, 80] Raw internal identifiers in logs (logger follow-up unaddressed).**
  Sites: payments routes_payments.ts:215 (`user_id`), routes_coupons.ts:246 (`issuedBy`),
  :346 (`userId`, plus coupon `code` at :122,:246,:346); compliance routes_me.ts:173,210,269
  (`userId`), services_audit.ts:58 (`targetId`). Only routes_sbom.ts:43 truncates. Field
  names also drift (`err` vs `error`, `userId` vs `user_id`). logging.md: "log a hashed or
  truncated form, not the raw value". Fix: add `idForLog(id)` (8-char prefix or SHA-256
  prefix) to `_shared/templates/logger.ts` with a test, migrate the sites, standardize on
  snake_case `user_id`/`error`.
- **X6 [Warning, 80] Undocumented `DbClient` contract** — every backend template imports
  `../db/client`; no skill ships or specifies it; compliance's transaction depends on
  connection pinning. Fix in project-bootstrap Step 1 (contract incl. `transaction(fn)`).
- **X7 [Suggestion, 90] Version pins rot within weeks — second consecutive run.** The T-tasks
  refreshed pins instead of adopting the prior recommendation; seven weeks later: stripe
  23.0.0→23.2.0, posthog-js 1.438.7→1.456.2 (pinned in two skills), i18next/react-i18next/
  @anthropic-ai/sdk each a major behind. testing-setup's dynamic "pick `<V>` via `npm view`,
  record it" (:158-168) is the pattern to copy everywhere.
- **X8 [Suggestion, 70] Resume stubs say "skip Steps 1–2"** in testing (:40), i18n (:19),
  powerpoint (:25), brand router (:28) and react-app-path.md:6 — where Step 2 is a checklisted
  install step (i18n, powerpoint, brand) and Step 1b has no checkbox (testing, i18n,
  powerpoint). Replace every stub with "skip Step 1 (inputs); jump to the first unchecked id"
  and give every 1b step an id.
- **X9 [Suggestion, 65] Uniform routing line** (`Model routing: Sonnet for implementation
  steps…`, line 9 of all nine) still unchanged. Smoke cost split: Opus orchestrator $5.00,
  Sonnet sub-agents $10.68, Haiku $0.05. Only analytics Step 3 and bootstrap Step 4 warrant
  an override; say so there and delete the line elsewhere.
- **X10 [Suggestion, 70] SKILL.md size ceiling**: auth 500, payments 497, analytics 472,
  testing 472, compliance 464 — every fix above must be net-zero. Extract Operational
  Readiness and test-case lists to `references/` per skill (payments' i18n-keys precedent).
- **X11 [Note] Rule linkage (dim 9)**: only two template comments cite rules
  (sbom_cron.ts:42 → retry-idempotency.md, mismatched on 429; check-namespaces.ts:3 →
  architecture.md "Fitness functions", consistent). No SKILL.md restates rule text, so drift
  risk is limited to template behavior (X5, sbom 429).

## Verdict summary (performance per token)

| Skill | Lines | Verdict leaning | One-line reason |
|---|---|---|---|
| project-bootstrap | 211 | KEEP | Cheap orchestrator; fix i18n ordering, prototype contract, summary drift |
| testing-setup | 472 | KEEP | Foundation; own ci.yml, add foundation verify |
| auth-setup | 500 | KEEP (trim) | Strong security spec; migration location; at size ceiling |
| payments-setup | 497 | KEEP | Correct money paths; migration location, coupon codes in logs |
| compliance-setup | 464 | KEEP | Broad scope; 429 rule mismatch, readiness drift, txn contract |
| analytics-setup | 472 | KEEP | Only real planning step; delete contradictory init() line |
| i18n-setup | 364 | KEEP | Good guards; ordering + pins |
| powerpoint-addin-setup | 364 | KEEP | Prior fixes landed; add manifest validate |
| brand-knowvah | 47+395+245 | KEEP | Split done; guard localStorage, record project type |
| _shared | 66+59 | KEEP | Protocol paid off; logger needs id redaction |

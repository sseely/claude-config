# Self-improve Phase 3 — dedup, score, filter (2026-11-30)

Inputs: phase1-A, -B, -C, -X (Discovery Summary), phase2-builtin, -D, -E1, -E2,
-F, -G, -H. Agent I not read (its rows are not findings). Scoring is inline
per `skills/code-review/references/scoring-rubric.md`, in `files` scope, so
nothing is dropped as pre-existing. Filters: 0-24 drop; 25-49 Note or
Suggestion; 50-74 capped at Suggestion; 75+ kept at the source's severity.

Usage weighting: `/skill-doctor` counts (builtin note) set frequency. A
verified defect in a skill with 0 recorded uses is capped at 70 ("not hit in
practice"), unless it is a security finding or the skill runs through another
skill (the setup skills run via project-bootstrap, 5 uses).

Tags: `[user-decision: permissions]` covers permission rules, allow/deny
rules, hook wiring in settings files, the stale `~/.claude/.claude/` profile,
and (per decisions.md #4) other settings-file edits. `[user-decision: product]`
marks findings that need a human product call. The autonomous mission applies
neither. `[security]` = scored under the security floor.

"Verified" = re-read from source in this pass. Otherwise the score rests on
the agent's file:line evidence and does not exceed the agent's confidence.

---

## 1. Findings (deduplicated, scored, filtered)

### Critical

None. F's Critical (relative `docs/reference/` pointers) was re-read and
downgraded. See P3-13 and contradiction record R1.

### Warning

- **P3-01 | Warning | 90 | `rules/model-routing.md:12-13`; `skills/self-improve/references/phase1-research-agents.md:78,82,93-95`**
  - Issue: `fable` resolves to `claude-fable-5-2` since v2.1.321 (2026-11-09), but the rule says `claude-fable-5-1` (v2.1.257+). The research table says `fable` = 5-1 "on v2.1.255+" and `best` = "whatever fable resolves to". Since 2.1.321, `best` resolves to the same model as `opus`. Verified.
  - Fix: set the alias line to `fable`=`claude-fable-5-2` (v2.1.321+; 5.1 still selectable by ID). Add to the pricing sentence: "Fable 5.2 $8/$40 (2x Opus 5.5)". Add: "Fable 5.2 defaults to `medium` in Claude Code". In phase1-research-agents.md:78, set `best` to "same model as `opus`" and drop the version clause at :82 (:88-90 already points to the rule). Change the plain-ID example at :93-95 to `claude-fable-5-2`.
  - Sources: A, B (B1, B2), C (cross-agent note, C12), E1 (self-improve Suggestion 85).

- **P3-02 | Warning | 80 | `settings.json:391-396`; `rules/model-routing.md:23-28`**
  - Issue: the top-level `effortLevel: "high"` reaches only Opus 5, Fable 5.1 and older models (model-config doc). The only per-model key is `claude-opus-5-5`. So `/model fable` sessions (Fable 5.2), `fallbackModel: ["sonnet"]` turns and the 29 `model: sonnet` agents without `effort:` all run at `medium`. The routing table says Fable runs at `high`/`xhigh`. The Fable 5.2 guide says the model ends turns early more often at low/medium effort. The issue-queue is unaffected because it passes `--effort high` (`session.sh:186`). Verified (settings.json, agent counts: 34 sonnet, 5 with `effort:`).
  - Fix:
    - (a) Rule, which the mission can apply: add to the Effort note "a top-level `effortLevel` does not reach 5.5-era models or Fable 5.2; save per-model keys under `modelSettings`". Add the subagent precedence chain (`CLAUDE_CODE_EFFORT_LEVEL` > caller's turn effort > `CLAUDE_CODE_SUBAGENT_EFFORT` > model default) in one line.
    - (b) Settings, human-applied: add `"claude-fable-5-2": {"effortLevel": "high"}` under `modelSettings` (or run `/effort high` once in a Fable session). Optionally set `CLAUDE_CODE_SUBAGENT_EFFORT` as a fleet floor. Mark the top-level key as legacy.
    - Related, LOW confidence: `/usage` says "Check which model general-purpose subagents use" (25% of 24h usage). Those subagents inherit the Opus session model. Decide whether a subagent model default is wanted.
  - Sources: A, B (B6, item 1), G (context), builtin (/usage).
  - Tags: `[user-decision: permissions]` (part b only, settings file).

- **P3-03 | Warning | 80 | `skills/plan-mission/SKILL.md:38-39,65,73-75`; `skills/issue-queue/scripts/lib/session.sh:185-186`; `rules/parallelism.md:46-51`**
  - Issue: in unattended mode the GitHub issue body becomes the feature description with no untrusted-content marking. Unattended mode removes the human gate (no AskUserQuestion; Phase 3 takes its own recommendation), and the planner runs headless. Only the `queue:ready` label gates the input. Comment reads are author-filtered (`plan.sh:93`); the body is not, and an issue author can edit it after labelling.
  - Reachability: dot-engine, elk-engine and plantuml-engine are PUBLIC repos (`gh repo view`), so this is reachable by an untrusted caller. Mitigations: auto-mode classifier, guard-bash, `--permission-prompts none`, and no agent merges a PR.
  - Fix: wrap the issue body in a random-ID untrusted-content tag, with the Opus 5.5 note that instructions inside it are data. Also do one of: require body author = `PLAN_GH_LOGIN`, or require that the body is unchanged since the label event (`gh api .../timeline`). Add a one-line "mark externally sourced text" slot to parallelism.md:46-51.
  - Sources: C (C10), G (W7). Pre-existing.
  - Tags: `[security]`.

- **P3-04 | Warning | 85 | `rules/parallelism.md:46-47`; `docs/reference/agent-prompt-template.md:30`; Required-Rules footers in 30 agent files (e.g. `agents/02-language-specialists/typescript-pro.md:137-146`)**
  - Issue: "subagents start blank — no history, no CLAUDE.md, no auto-loaded `rules/`" is false. Subagents load CLAUDE.md and the 18 unscoped rules; path-scoped rules load only on a matching Read/Write/Edit. Effect: agents are told to re-Read 2-8 resident rule files (typescript-pro: about 17 KB), and orchestrators restate rule content in prompts. Verified; confidence in record R2.
  - Fix:
    - parallelism.md:46-47: "subagents start without conversation history or auto memory; CLAUDE.md and unscoped rules load; path-scoped rules load only when the subagent reads a matching file".
    - Agent footer, regenerated via `scripts/normalize-agents.py`: "Unscoped rules are already in context; Read a path-scoped one (api-design, diagrams, observability, retry-idempotency, string-formatting) before relying on it."
    - Update agent-prompt-template.md:30 to match.
  - Sources: F (Warning), G (N2). Contradicts the rationale in C1 and D (records R2, R9).

- **P3-05 | Warning | 85 | `hooks/test_check_complexity.py:32-36,145-158,388`; `hooks/complexity-ignore:7,13-14`**
  - Issue: the 2026-11-30 fleet-signals "Hook Tests fail" row comes from a non-hermetic fixture. `IGNORE_EXACT_MATCH=~/git/knowvah/plantuml-ts/src/core/math/AsciiMath.ts` and `IGNORE_PREFIX_MATCH=~/git/plantuml/LICENSE` no longer exist (verified with `ls`), so the checks report "fixture path missing" and `test_all` fails. Same cause: commit e8cce89 left stale entries in complexity-ignore (`~/git/plantuml`, `~/git/plantuml-ts/src/diagrams/class/class-notes.ts`). They exempt nothing.
  - Fix: build both fixtures in a tempdir with a synthetic ignore file, so the test does not depend on machine paths. Drop or repoint the two dead ignore entries. Re-run the hook suite and record a passing fleet-signals row.
  - Sources: D (two Warnings), B (drift check observed the failing row).

- **P3-06 | Warning | 75 | `templates/autonomous-settings.json:78,95,96`; `~/.claude/.claude/settings.json:78,81,96,97,127,129`; `.claude/settings.pre-autonomous.json:32`**
  - Issue: allow rules that mix `*` with the trailing `:*` are matched as literal prefixes and never match: `Bash(python3 hooks/*:*)`, `Bash(python3 scripts/*:*)`, `Bash(curl -s https://raw.githubusercontent.com/**:*)`, `Bash(python3 evals/*:*)`, `Bash(bash scripts/test_*:*)`, `Bash(scripts/test_*.sh:*)`. `Write(./**)` is never consulted. Claude Code prints 7 startup warnings on every headless run. The template copy goes into every project that enters autonomous mode, so those allows silently fall to the classifier. The pre-autonomous backup also restores the dead `Write(./**)` on `off`. Verified (grep, CLI warning text).
  - Fix: rewrite each as `Bash(python3 hooks/:*)` (prefix form) or `Bash(python3 hooks/*)` (glob form). Delete `Write(./**)` from the profile and the backup, keeping `Edit(./**)`. Or delete the stale profile per S-036.
  - Sources: builtin, D (Suggestion), H (dead content).
  - Tags: `[user-decision: permissions]`.

- **P3-07 | Warning | 75 | `skills/code-review/SKILL.md:78-100,134-137` (vs :65-66)**
  - Issue: in `diff` scope (the default staged review, `/review-pr`, and the issue-queue review stage on every mission), Step 1 still runs a whole-repo `find` and tells all 11 Sonnet agents to "work through the full inventory systematically". A 2-file diff gets a whole-repo sweep. Verified. Frequency is high (43 uses/7d, and every queue mission).
  - Fix: in diff scope the inventory is the touched files plus their direct importers and importees. The whole-repo `find` is for files scope only. Diff-scope agents open other files only by following imports.
  - Sources: E1.

- **P3-08 | Warning | 75 | `docs/reference/autonomous-execution.md:122-133`; `skills/plan-mission/SKILL.md:385-392`; `post-compact-context.md:26-28`**
  - Issue: the base protocol, the brief generator, which writes the stop list into every brief (576 uses/7d), and the post-compact Write-Set section all STOP on ordinary obstacles: "external service behaves unexpectedly", "files outside write-set need changes", "task was mis-scoped". The Fable 5.2, Fable 5.1 and Opus 5.5 guides (Tier 1) say to diagnose and work through these and to stop only on deliberate blockers. The repo already overrides this in `skills/issue-queue/scripts/lib/execute.sh:76` ("A task's write-set is a plan, not a limit"). Verified.
  - Fix:
    - "External API behaves unexpectedly: diagnose, retry, use an alternative; stop only if no task can proceed."
    - A write-set excursion becomes a decision-journal entry, not a stop. Keep the existing one-writer-per-file batch rule.
    - "Always include" keeps: architecture decision contradicted; 2 consecutive gate failures.
    - Add "finish every unblocked task; list the blocked ones".
    - Apply the same to post-compact :26-28.
  - Sources: C (C6), G (W3).
  - Tags: `[user-decision: product]`. This loosens the human-stop guardrails for every unattended run. The evidence is strong (record R7), but the change narrows when autonomy halts, and that is the owner's call.

- **P3-09 | Warning | 75 | `rules/memory.md:9-10`; `CLAUDE.md:52`**
  - Issue: "Read `.agent-notes/` ...; do not re-investigate what is already known" tells the model to trust notes without checking them, and `CLAUDE.md:52` makes the read mandatory before every task (45+ files). Tier 1 (Fable 5.2: cautions pile up and get followed) and Anthropic memory research (wrong notes compound) say to verify notes and prune them. This run had a live example: H flagged this run's own notes as stale duplicates. Verified.
  - Fix: memory.md:9-10: "Read `.agent-notes/`; treat each entry as a claim. Before acting on one, check it against current source. Mark superseded notes; delete those whose reason no longer holds."
  - Sources: G (W4), C (C5 a/b). Record R5.

- **P3-10 | Warning | 75 | `rules/extended-thinking.md:3-11,21-28`; `skills/plan-mission/SKILL.md:494,496,501-502`**
  - Issue: the rule treats thinking as something to turn on ("Use extended thinking...", "Request it explicitly: 'Think through the trade-offs...'", "invoke extended thinking before committing"). On 5.x models thinking is adaptive-only (model-routing.md:26-27), and per Tier 1 effort is the primary lever; think-more prompt lines are unreliable. A running model cannot raise its own effort, so the self-assessment trigger gives it no action. The most-used skill repeats the pattern: "Opus + adaptive thinking"; "Request extended thinking for Phase 3 and 5 explicitly". Verified.
  - Fix:
    - extended-thinking.md:3-11: "Raise effort (`xhigh`/`max`) for architecture trade-offs, ambiguous bugs, mission planning, threat modeling; defaults per model in `model-routing.md`."
    - :26: "write out each approach's trade-offs (decision journal in autonomous mode) before choosing".
    - plan-mission: delete :501-502; table cells "Opus, effort `xhigh` (pass `effort: \"xhigh\"` on the Agent call when delegating Phase 3/5)".
  - Sources: C (C2), F (Warning), H (verbose rewrite), G (S1). Record R4. Same file as P3-41; edit together.

- **P3-11 | Warning | 75 | `rules/model-routing.md:52-61`; `post-compact-context.md:24`**
  - Issue: the Fable compensation block says "Encourage subagents" and "overrides `rules/parallelism.md`'s single-agent default whenever the session model is Fable". The Fable 5.2 guide (Tier 1) lists "standing instructions to delegate" as the first thing to review: subagents dominate session cost, and at xhigh/max Fable 5.2 spawns reviewers of its own work. The block predates Fable 5.2. Post-compact :24 restates "use async subagents" after every compaction. Verified.
  - Fix: replace the override sentence and the bullet with "When delegating, prefer async subagents that let the lead keep working; parallelism.md's justification test still applies; subagents dominate session cost." Add the 5.2-guide citation. Delete post-compact :24 (also P3-37).
  - Sources: B (item 4), C (C3, C12), G (N2). Record R6.

- **P3-12 | Warning | 75 | `skills/code-review/SKILL.md` (name); callers `skills/review-pr`, `skills/issue-queue`**
  - Issue: the user skill `code-review` shadows the bundled `/code-review` (skills doc precedence; the session skill list shows only the user description). The bundled skill gained REVIEW.md support, whole-branch review, Important/Pre-existing/Nit marks and effort guidance (2.1.311-2.1.333), and `/simplify` now owns cleanups. None of that is reachable. 43 uses/7d. Verified (session listing).
  - Fix: choose deliberately. Either rename the custom skill (e.g. `deep-review`) and update the review-pr and issue-queue callers, or keep the shadow and record why in the skill. Benchmark one PR both ways first.
  - Sources: A.
  - Tags: `[user-decision: product]`.

- **P3-13 | Warning | 80 | `skills/plan-mission/SKILL.md:80-83` (vs Phase 8 :427-446); `skills/issue-queue/SKILL.md:74-77`**
  - Issue: unattended mode says "Write no brief when any of these holds", but three blocked conditions (red baseline, dirty tree, branch state) are Phase 8 checks, and Phase 8 runs after Phase 7 has written the brief. A blocked unattended run leaves a brief in `plans/<name>/` that nothing cleans up. issue-queue documents a parking step, `.claude/plan-drafts/<name>/`, that exists nowhere (grep: only issue-queue/SKILL.md:76). Verified.
  - Fix:
    - In unattended mode, run the Phase 8 tree, baseline and branch checks before Phase 7. Keep only the write-set existence check after it.
    - Delete the plan-drafts sentence, or define parking in plan-mission and link to it.
    - Add a short "Brief contract" section to plan-mission (location, tracked or ignored, what a blocked run leaves, what an executor needs mounted), and have issue-queue and sandbox link to it.
  - Sources: E1 (plan-mission Warning, issue-queue Warning, cross-skill C3).

- **P3-14 | Warning | 80 | `skills/self-improve/SKILL.md:22-34`; `references/phase0-recall.md`; `references/fleet-monitoring-drift.md:26-27,50-54`**
  - Issue: nothing archives the prior run's undated `self-improve-phase*.md` notes. Agent G's and Agent I's launch conditions only check that files exist, so a leftover note fires them with stale content. This run's orchestrator renamed the 2026-10-08 notes by hand (git status R entries). Verified (no rename step in SKILL.md or phase0-recall.md).
  - Fix: add Phase 0 step 0: "rename every undated `.agent-notes/self-improve-phase*.md` to `self-improve-<its run-start date>-phase*.md` before launching any agent". Point fleet-monitoring-drift.md at the newest dated B note.
  - Sources: E1.

- **P3-15 | Warning | 85 | `~/temp/scaffold-smoke/vitest.log:224-225`; `plans/code-review-tasks-2026-10-08/decision-journal.md:87`**
  - Issue: the D15 scaffold-smoke gate result was FAIL, and it was never recorded: "Test Files 1 failed | 15 passed; Tests 1 failed | 152 passed". The failure is a consent-gate test timeout plus an `audit_logs_actor_id_fkey` violation. The bootstrap agent claimed 153 passing. The journal's last row still says "Batch 6 held until the D15 gate reports". Verified.
  - Fix: record the result in the decision journal, triage the 8 smoke observations (`~/temp/scaffold-smoke/.agent-notes/bootstrap-smoke-2026-10.md`) into tasks, and re-run the gate after the fixes.
  - Sources: E2 (X1).

- **P3-16 | Warning | 80 | `skills/payments-setup/backend/routes_coupons.ts:122,246,346`; `routes_payments.ts:215`; `skills/compliance-setup/backend/routes_me.ts:173,210,269`; `services_audit.ts:58`; `skills/_shared/templates/logger.ts`**
  - Issue: the templates log the raw coupon `code` at info. That code is a bearer credential redeemable for paid credits (security.md "Never log ... tokens"). They also log raw `userId`/`issuedBy`/`targetId`, against logging.md ("log a hashed or truncated form"). This is the T39 follow-up the decision journal recorded as open (journal:86). Field names also drift (`userId` vs `user_id`, `err` vs `error`). Verified (`code` at :122,:346).
  - Fix: add `idForLog(id)` (8-char or SHA-256 prefix) with a test to `_shared/templates/logger.ts`. Log `code_prefix` or a hash, never the code. Migrate the sites. Standardize on `user_id`/`error`.
  - Sources: E2 (payments Warning, compliance logging Warning, _shared Warning, X5).
  - Tags: `[security]`, pre-existing.

- **P3-17 | Warning | 80 | `skills/auth-setup/SKILL.md:121-138`; `skills/payments-setup/SKILL.md:143-150`; `skills/i18n-setup/SKILL.md:212`; `skills/testing-setup/test/globalSetup.ts:83-84`; `skills/_shared/progress-protocol.md`**
  - Issue: no skill owns migration location.
    - auth and payments apply SQL directly to `$DATABASE_URL`, which may be production, with no confirmation, and never write it to `src/db/migrations/`. globalSetup applies only that directory, so the test DB lacks the auth and payments tables.
    - Both name their file `001_`, so the FK order collides.
    - globalSetup's `readdirSync` throws ENOENT when the directory does not exist.
    - Only compliance does it right (`compliance-setup/SKILL.md:101-118`).
    - Verified (auth :121-126).
  - Fix: one rule in the shared protocol: "write each migration to `src/db/migrations/` with the next free prefix (compliance's procedure); never apply to a remote DB without explicit user approval; the test harness applies them". Guard `readdirSync` with `existsSync`.
  - Sources: E2 (auth, payments, i18n Warnings, X2, testing Suggestion 65).

- **P3-18 | Warning | 80 | `skills/project-bootstrap/SKILL.md:87-95`; `skills/i18n-setup/SKILL.md:202-228`**
  - Issue: bootstrap runs `i18n-setup` (2) before `auth-setup` (3), but i18n Step 8 needs the users table, `/api/me`, `src/types.ts` and the auth middleware. The smoke agent had to improvise. Verified (order).
  - Fix: move i18n after auth, or state that i18n Steps 8/8b are deferred until auth-setup is `[x]`.
  - Sources: E2.

- **P3-19 | Warning | 80 | `skills/testing-setup/SKILL.md:372-388`; `skills/compliance-setup/SKILL.md:363-378`; `compliance-setup/github/workflow_i18n_audit.yml:5`**
  - Issue: testing-setup Step 11 writes `ci.yml` with no merge clause, and it runs last. compliance Step 6 runs earlier and "merges" SBOM and i18n-audit jobs into a `ci.yml` that does not exist yet, so they are overwritten. Both define an `i18n-audit` job.
  - Fix: testing-setup owns `ci.yml`, including i18n-audit. compliance writes `.github/workflows/sbom.yml` as its own file and drops workflow_i18n_audit.yml.
  - Sources: E2 (testing Warning, X4).

- **P3-20 | Warning | 80 | `skills/compliance-setup/backend/sbom_cron.ts:120,129`**
  - Issue: `err.status < 500` makes a SendGrid 429 terminal, while the comment at :42 cites retry-idempotency.md, which retries 429 after `Retry-After`. Also, 5xx retries "indefinitely", against the rule's max of 3 attempts. Verified (:120, :129).
  - Fix: treat 429 as transient and honour `Retry-After`. Add an attempt-count column or a max-age cutoff.
  - Sources: E2.

- **P3-21 | Warning | 85 | `skills/analytics-setup/SKILL.md:246-247` vs `:252`**
  - Issue: bullet 1 says that without compliance-setup you replace the Termly block with a direct `init()`. Bullet 3, and the template at `AnalyticsContext.tsx:71-73`, use `applyConsent(true)`. A direct `init()` leaves `granted.current` false, so `capture`/`identify` silently do nothing. Verified.
  - Fix: delete bullet 1.
  - Sources: E2.

- **P3-22 | Warning | 75 | `skills/project-bootstrap/SKILL.md:32-42`; `skills/compliance-setup/backend/routes_sbom.ts:55-86`**
  - Issue: the base-prototype contract is undocumented. Every backend template imports `createDbClient`/`DbClient` from `../db/client`, but no skill specifies it, and scaffold-smoke supplies its own client. compliance's `BEGIN … FOR UPDATE … COMMIT` runs as separate `query` calls, which is correct only on a pinned connection. On a pooled or HTTP driver the F047 race returns silently.
  - Fix: bootstrap Step 1 checks for the files and states the `DbClient` interface, including `transaction(fn)`. routes_sbom uses it.
  - Sources: E2 (bootstrap Warning, compliance Warning, X6).

- **P3-23 | Warning | 75 | `skills/project-bootstrap/SKILL.md:151-154`; `skills/auth-setup/SKILL.md:444-454`; `skills/payments-setup/SKILL.md:427-444`; `skills/analytics-setup/SKILL.md:409-420`; `skills/testing-setup/SKILL.md:25-28`**
  - Issue: bootstrap fail-stops on each sub-skill's verify step, but those steps need live OAuth/Stripe/PostHog credentials that bootstrap defers, and none of them runs its own `write-tests` output. testing-setup's foundation phase has no verify step at all. The smoke agent silently substituted test runs.
  - Fix: the gating verify is `tsc --noEmit` plus `npx vitest run <the skill's test files>`. Move live-flow checks to a "Manual checks after secrets are set" list. Add a foundation verify: `tsc`, `docker compose config`, and a psql probe.
  - Sources: E2 (X3, testing Warning, auth Warning). G S7 (summary verification status) is merged here: add `Checks run:` / `Not run:` lines to the auth and payments summaries.

- **P3-24 | Warning | 75 | `skills/project-bootstrap/SKILL.md:176-202`**
  - Issue: the final-summary template has drifted from the sub-skills. The Stripe webhook line lists only `checkout.session.completed`, but payments-setup:369-373 requires all three `checkout.session.*` events, so delayed payments are never credited. There is no analytics line, and the R2, PostHog, Google/Microsoft and Anthropic secrets are missing.
  - Fix: replace the literal list with "concatenate each run sub-skill's Summary/Next-steps block".
  - Sources: E2.

- **P3-25 | Warning | 75 | (CLI) sign-in expiry**
  - Issue: every headless run prints "this sign-in ends between 2026-12-07 and 2026-12-10 ... use claude setup-token for unattended jobs". The issue-queue drivers run unattended `claude -p` sessions and will stop authenticating within 7-10 days.
  - Fix: user-run `claude auth login` before Dec 7, and `claude setup-token` for the queue drivers' environment.
  - Sources: builtin.
  - Tags: `[user-decision: product]` (credential action, user-run).

(Carried-forward Warning: S-036, section 4.)

### Suggestion

Settings, hooks and permissions (all human-applied):

- **P3-26 | Suggestion | 60 | `settings.json` (10 `it2 handle-agent-hook` entries, added today in 28684b2)**
  - Issue: all 10 entries are sync, with no timeout and a hard-coded `/Users/scottseely/...` path. The matcher-less PreToolUse and PostToolUse entries add two synchronous spawns per tool call. Verified.
  - Fix: confirm it2's output contract, then add `"async": true` to every entry except PermissionRequest. Use `~` for the path.
  - Sources: A, D.
  - Tags: `[user-decision: permissions]`.
- **P3-27 | Suggestion | 55 | `settings.json:~47-57`**
  - Issue: broad allows remain (`cargo:*`, `go:*`, `dotnet:*`, `pip:*`, `git reset:*`, `git rebase:*`, `git push origin:*`). The force-push deny patterns miss the `+refspec` form (`git push origin +main`).
  - Fix: narrow to build/test verbs. Add deny `Bash(git push * +*)`.
  - Sources: D.
  - Tags: `[user-decision: permissions]`.
- **P3-28 | Suggestion | 40 | `templates/autonomous-settings.json`**
  - Issue: the autonomous template lacks three new settings: `permissions.blockWritesOutsideWorkingDirectories` (2.1.314; note it also removes EnterWorktree/ExitWorktree), env `CLAUDE_CODE_RETRY_WATCHDOG_MAX_USAGE_LIMIT_WAIT_MS` (so an overnight run ends instead of waiting for a weekly reset), and env `CLAUDE_CODE_DISABLE_AGENT_PROGRESS_SUMMARIES=1` (small saving).
  - Fix: add all three.
  - Sources: A.
  - Tags: `[user-decision: permissions]`.
- **P3-29 | Suggestion | 30 | `settings.json` hooks**
  - Issue: some hook events with a possible use are unwired.
  - Fix: `PreSkillShellCommand` routed through guard-bash deny logic (plugin and MCP skills can inject `!` commands). `PostToolBatch` for one end-of-batch complexity check. A log-only `PreModelSwitch` for Fable/Opus reroutes (A carry-forward). Do not wire SubagentStart for rule pointers (record R9).
  - Sources: A, D.
  - Tags: `[user-decision: permissions]`.

Model routing and rules:

- **P3-30 | Suggestion | 70 | `rules/parallelism.md:53-55`; `CLAUDE.md:40`; `skills/plan-mission/SKILL.md:359-371`**
  - Issue: delegation defaults sit outside the justification test.
    - parallelism.md:53 "**Default rule:** ... run them in parallel" competes with :6 "Default to single-agent".
    - CLAUDE.md:40 "delegate when the task clearly falls within a specialist's domain" is not one of the three justifications.
    - The brief template marks every batch "(parallel)" with "→ agent: [type]" per task.
  - Fix: retitle :53 "Once multi-agent is justified (above):". CLAUDE.md:40: "delegate only when `rules/parallelism.md`'s justification test passes". Template: "agent: inline | [type]"; mark a batch parallel only when it meets the test.
  - Sources: F (Warning 70), C (C3), G (S4, S5). Record R8.
- **P3-31 | Suggestion | 70 | `rules/code-principles.md:77-80`**
  - Issue: the resident Naming section mandates the folder layout `src/{api,services,...}` ("Deviations documented in the project's CLAUDE.md") and camelCase/PascalCase/UPPER_SNAKE_CASE for every language. That contradicts PEP 8, Rust, Go and .NET idioms, and plan-mission:471-473 ("use the project's existing patterns").
  - Fix: "Greenfield: use this layout. Existing projects: match the existing layout." And "Use the language's idiomatic case; JS/TS: camelCase / PascalCase / UPPER_SNAKE_CASE."
  - Sources: F (Warning 75), G (S2).
- **P3-32 | Suggestion | 50 | `rules/model-routing.md:14-15`**
  - Issue: "Bedrock/Vertex resolve older versions and Foundry's `opus` is 4.6" is stale. Since 2.1.332 Foundry and Google resolve `opus`/`sonnet` to 5.5; Bedrock `sonnet` = 4.5; every non-API provider's `haiku` = 4.5.
  - Fix: "Anthropic API mapping. Other providers lag on `sonnet`/`haiku` (model-config provider table); pin with `ANTHROPIC_DEFAULT_*_MODEL`."
  - Sources: B (B3).
- **P3-33 | Suggestion | 50 | `rules/model-routing.md:19-34,63,70`**
  - Issue: the trims and stale wording in this file.
  - Fix:
    - Compress the version-gate/effort blockquote, keeping P3-02's added sentence.
    - Drop the duplicate "Fable still owns the long-horizon autonomous row" at :33-34.
    - :63: cite `code.claude.com/docs/en/model-config` instead of "the model-config doc".
    - :70: "Max effort for routine tasks | ... | `medium` default; `xhigh`/`max` only for 3+ approaches".
    - The `(T42)` / `/doctor prompt-audit` line is handled under S-032.
  - Sources: H, F. Do this after P3-01, -02 and -11 (same file).
- **P3-34 | Suggestion | 45 | `rules/parallelism.md:3,29-44,61-69,73-82`**
  - Issue: "~15×" has no source; Anthropic's multi-agent post gives ~15× vs chat and ~4× for a single agent. "File ownership rules" has 7 bullets, over the ≤6 budget, and bullets 2 and 5 both say "collapse". The spawn-depth and resumption sections are long.
  - Fix: cite the post with both ratios. Merge bullets 2 and 5. Apply H's compressed rewrites for :61-69 and :73-82.
  - Sources: F, H. Do this after P3-04 and -30 (same file).
- **P3-35 | Suggestion | 60 | `CLAUDE.md:5-6,29-30`; `rules/parallelism.md:8-9`**
  - Issue: main-session instructions ("briefly summarize ... Identify any agents used"; "Present an outline for review"; "present it for review") reach subagents and compete with callers' "no preamble, no trailing summary" contracts. Separately, the report instruction lacks the Tier 1 "lead with the outcome" guidance.
  - Fix: prefix them with "In the main session:" and add "(a subagent follows its caller's output and review instructions)". Append to :6: "Lead with the outcome; write for a reader who has not seen the tool calls."
  - Sources: F (Warning 65), C (C11). Record R10.
- **P3-36 | Suggestion | 60 | `CLAUDE.md:17,19-21,23-25,41,44,46-48,50-52,54-56,58-60`**
  - Issue: these pointer sections restate rules that are already resident, about 1.1 KB on every request. `:41` "Agent descriptions are loaded automatically" carries no instruction. `:44` describes agent-team, whose env var is not set. `:21` "load automatically" is wrong for the 5 `paths:` rules.
  - Fix: delete the duplicate pointers and :41/:44. If :21 is kept, say that scoped rules load on matching file reads. Apply H's Agents-section compression after P3-30's :40 edit.
  - Sources: F, H.
- **P3-37 | Suggestion | 60 | `post-compact-context.md:1,3-7,8-15,23-25`**
  - Issue: the post-compact file has three problems.
    - The Model Routing, Commit Format, Opus/Fable and defect lines repeat unscoped rules that are already re-injected from disk.
    - `:12-15` restores the `(TN)` mission commit format in interactive sessions.
    - The re-read list omits the protocol doc that autonomous-execution.md:7 says to re-read after every compaction, and the heading "(restored rules; do not paraphrase)" is wrong for a condensed file.
  - Fix: delete :8-15 and :23-25. Add "(0) `~/.claude/docs/reference/autonomous-execution.md`" to the re-read list. Retitle "Post-Compaction Context (condensed; sources in rules/)". Compress the counters per H.
  - Sources: F, H. P3-08 covers :26-28.
- **P3-38 | Suggestion | 45 | `rules/diagnosis.md:29,49,55-65`**
  - Issue: :55-57 repeats the two-counter text in autonomous-execution.md:10-13 and post-compact. :59-65 "Scope of change" is about 85 words. :29 "(non-negotiable)" and :49 bold-caps escalation go against prompting-quality.md:11-13.
  - Fix: reduce :55-57 to one line. Apply H's 24-word rewrite of :59-65. De-escalate :29 and :49.
  - Sources: H, F. Record R11.
- **P3-39 | Suggestion | 45 | `rules/lsp.md:15-20`**
  - Issue: :15-20 restates the priority list at :9-13.
  - Fix: delete :15-20 and append "Tables: `~/.claude/docs/reference/lsp.md`" to :13.
  - Sources: H, F.
- **P3-40 | Suggestion | 45 | `rules/code-principles.md:22-24,61,66-67`**
  - Issue: `## SOLID` is a name list the model already knows. :66-67 says "not restated here" right after restating the limits. :61 is an orphan line with no blank line before it.
  - Fix: delete the SOLID section, delete "— not restated here", add the blank line.
  - Sources: H, F.
- **P3-41 | Suggestion | 55 | `rules/extended-thinking.md:13-19`; `rules/model-routing.md` anti-pattern table**
  - Issue: per Tier 1, at `xhigh`/`max` Sonnet 5.5 starts its own review rounds and reviewer subagents; a stop line cut cost by about a third with no quality loss. Self-refine passes are redundant there.
  - Fix: scope self-refine to `low`/`medium` effort. Add the anti-pattern row "Sonnet at `max` for scoped work | more subagent fan-out, scope drift | `high`/`xhigh`; 'when checks pass, stop and report'".
  - Sources: C (C1), A. Record R3.
- **P3-42 | Suggestion | 50 | `agents/01-core-development/*.md`, `agents/02-language-specialists/*.md` (21 files)**
  - Issue: 19 of 21 agents have a `## Quality bar` command, but none says what to do when the check cannot run (grep "did not run": 0/21). `devops-engineer.md:29-30` is a bare noun phrase.
  - Fix: add via `scripts/normalize-agents.py`: "Before reporting done, run the Quality bar command. If it cannot run, name the check you skipped and why."
  - Sources: C (C1), G (W5). Record R3.
- **P3-43 | Suggestion | 70 | `agents/02-language-specialists/typescript-pro.md`, `ruby-specialist.md`**
  - Issue: these two have no `## Output format`, `## Quality bar` or `## Boundaries` section; the other 19 do. Verified (`grep -L`). typescript-pro is used often.
  - Fix: add the three standard sections (Quality bar `npx tsc --noEmit && npm test` / `bundle exec rubocop && bundle exec rspec`). This also fixes the bare `testing.md` refs and the "≥90%" line at typescript-pro:120,137-144.
  - Sources: G (W6), F (Note).
- **P3-44 | Suggestion | 60 | `agents/01-core-development/frontend-developer.md:30-31,39`**
  - Issue: :30-31 cites "the Explicit-permission-required category", which is defined nowhere outside archived agents (verified by grep). :39 says error-handling.md covers "error boundaries, graceful degradation", and it covers neither.
  - Fix: drop the phrase (its list suffices). Change :39 to "throw vs return, message quality, external-call timeouts".
  - Sources: F.
- **P3-45 | Suggestion | 55 | `rules/string-formatting.md:3`, `rules/observability.md:3`, `rules/retry-idempotency.md:3`**
  - Issue: the shared glob omits languages the string-formatting table covers (C++, PowerShell) and jsx/cjs/mts/cts/swift/scala/c/h. Verified.
  - Fix: extend all three globs with `jsx,cjs,mts,cts,cpp,cc,cxx,hpp,h,c,ps1,psm1,swift,scala`.
  - Sources: F.
- **P3-46 | Suggestion | 45 | `rules/observability.md:3`**
  - Issue: the source-code glob misses the IaC and alert/dashboard config that :40-47 and :59-65 govern.
  - Fix: add `**/*.{tf,hcl}`, `**/{alerts,monitoring,dashboards,prometheus,grafana}/**`, `**/*{alert,slo,rule}*.{yaml,yml}`.
  - Sources: F.
- **P3-47 | Suggestion | 40 | `rules/api-design.md:3-4`**
  - Issue: the directory-only globs miss NestJS controllers, `routes.rb`, `routers/` and similar files.
  - Fix: add `**/*{controller,router,routes,handler,endpoint}*.*` and `**/{router,routers}/**/*`.
  - Sources: F.
- **P3-48 | Suggestion | 50 | `rules/retry-idempotency.md:16`**
  - Issue: a 2026-09-02 "Code review" HTML comment is still open and loads whenever the rule loads.
  - Fix: add "a timeout bounds one attempt; the retry envelope = attempts × timeout + backoff" and delete the comment.
  - Sources: H, F.
- **P3-49 | Suggestion | 45 | `rules/prompting-quality.md:7-13`; `rules/testability.md:18`; `rules/diagrams.md:10`**
  - Issue: "never" is listed as a generic prohibition keyword. Per Tier 1, Fable 5.2 (the queue executor) treats "never" as absolute. :8 recommends "must, always" while :11-13 warns against escalation, and the only difference is case.
  - Fix: add "Reserve 'never' for true absolutes; where an exception is acceptable, write 'ask before X'. Plain lowercase requirement words are fine; avoid all-caps or emphatic escalation." Optionally soften testability:18 and diagrams:10 (G N1).
  - Sources: C (C4), F, G (N1). Record R12.
- **P3-50 | Suggestion | 45 | `CLAUDE.md`; `skills/plan-mission/SKILL.md:202`**
  - Issue `[frontier-lag]`: no precedence rule exists for when documentation and code disagree.
    - Existing rule text: none states precedence. `code-principles.md:77-78` treats the project's CLAUDE.md as the authority for deviations, and plan-mission:202 reads CLAUDE.md/README as Phase 1 ground truth.
    - Conflicting finding: in arxiv 2610.30571 (Tier 4, Claude Code 2.1.302 + Sonnet 5.5), 86.4% of runs followed a stale CLAUDE.md over the code. One CLAUDE.md sentence moved that to 94.4% code-following and to 100% tests passing.
    - Case for re-evaluation: the experiment tested exactly this harness and model, and the fix is one sentence. But it is a single preprint on synthetic projects, and the doc-right/code-wrong case was untested.
  - Fix (if adopted): add, scoped to conventions, "When documentation and existing code disagree on a convention, follow the code and list each inconsistency in your final reply." In plan-mission Phase 1: "plan to the code; list conflicts under Phase 2".
  - Sources: C (C5c), G (S3). Record R5b.
- **P3-51 | Suggestion | 45 | `rules/prompting-quality.md:20-30,44-50`**
  - Issue: authoring-only rules (CLAUDE.md cap, charter cap, constraint budget) are resident in every project.
  - Fix: move them to a scoped rule with `paths: ["CLAUDE.md","rules/**","agents/**","skills/**"]`, keeping register shifting and brevity resident.
  - Sources: F.
  - Tags: `[user-decision: product]` (AD-1 owner call).
- **P3-52 | Suggestion | 40 | `rules/pr-workflow.md:33` vs `:38`**
  - Issue: :33 allows 1-3-line same-file fixes, while :38 says never to accumulate unrelated fixes.
  - Fix: append to :38 "... beyond the 1-3-line same-file allowance".
  - Sources: F.
- **P3-53 | Suggestion | 40 | `rules/architecture.md:23-24`**
  - Issue: the ADR trigger "adds a dependency" covers every new package.
  - Fix: "adds a new runtime service/framework dependency".
  - Sources: F.
- **P3-54 | Suggestion | 35 | `rules/prompting-quality.md:79-80`**
  - Issue: "Start a new session when switching..." gives the model nothing to do, since it cannot start sessions.
  - Fix: "Suggest `/clear` or a new session to the user when ...", or delete the line.
  - Sources: F.
- **P3-55 | Suggestion | 35 | `rules/security.md`**
  - Issue: nothing governs dependency adoption (vetting, pinning, lockfile commits). This is a prior gap and is still open.
  - Fix: add 3 lines.
  - Sources: F.
- **P3-56 | Suggestion | 40 | `docs/reference/prompting-quality.md:31-34`**
  - Issue: says the MOSAIC bands are "interpolated ... not stated", while the rule (:49-50) now calls them qualitative bands from the paper.
  - Fix: align the reference doc with the rule.
  - Sources: C.
- **P3-57 | Suggestion | 40 | `hooks/log-hook-event.sh:18-19`**
  - Issue: the comment says a Fable fallback reroutes to "the provider's default Opus". Fallback is by category: bio goes to Opus 5, cyber to Opus 4.8. Opus 5.5 and Sonnet 5.5 are fallback sources too.
  - Fix: reword the comment.
  - Sources: B (B4).
- **P3-58 | Suggestion | 40 | `docs/fleet/monitoring.md:48-49`**
  - Issue: the stated fleet-signals row format has 4 columns; the file has had 5 (Inventory Check) since 2026-09-20.
  - Fix: add the column to the stated format.
  - Sources: B.

Self-improve skill:

- **P3-59 | Suggestion | 60 | `skills/self-improve/SKILL.md:38,56`; `references/phase2-audit-agents.md:14-23`; `references/phase1-research-agents.md:323-325`**
  - Issue: Step 0 (built-in auditors, which write the builtin note) must run before D-H, and H, G and I read its output. SKILL.md never mentions Step 0, launches D, E1, E2, F and H with Phase 1, and leaves the builtin note out of the resume list.
  - Fix: SKILL.md:56: "Run Step 0 first; H launches when the builtin note exists". Make the same change in the scheduling paragraph and add the builtin note to the resume list.
  - Sources: E1.
- **P3-60 | Suggestion | 70 | `skills/self-improve/SKILL.md:13`; `skills/plan-mission/SKILL.md:9,216`; `skills/forge-app/SKILL.md:10,108-109`**
  - Issue: `TodoWrite` is disabled by default, and the Task tools are not offered on 5.x models (tools-reference.md:70,:635). The allowed-tools entries are dead. forge-app's probe-removal guard depends on the tool.
  - Fix: remove TodoWrite from allowed-tools. forge-app: mark every probe `FORGE-PROBE` and require `grep -rn FORGE-PROBE src/` to be empty before finishing.
  - Sources: E1 (C1, self-improve, forge-app).
- **P3-61 | Suggestion | 40 | self-improve references**
  - Issue: small reference drift across the self-improve files.
    - `finding-resolution.md:3` says "step 3–5" for steps that do not exist, and :48-56 restates the scoring thresholds.
    - `nist-refresh.md:3-5` misattributes registry duties to Agent C.
    - The completion paragraphs repeat SKILL.md.
    - The Agent I sweep `**` glob has no globstar and includes ignored skills.
    - The Agent G sampling rule cannot be met while `agents/01-core-development/` holds one file.
  - Fix: apply E1's pointer fixes. Agent I sweep: `git ls-files 'skills/*/SKILL.md' 'skills/*/references/*.md'`. G sampling: add "on shortfall, take the next directory".
  - Sources: E1, G (observation).
- **P3-62 | Suggestion | 40 | `skills/self-improve/references/phase2-audit-agents.md:17-18`**
  - Issue: Step 0 misses two built-in signals: `/status` now lists broken agent/skill files and hook matchers that never match (2.1.327), and `/usage` now has new warnings.
  - Fix: add `claude -p "/status"`, after verifying its output under `-p`. Record the `/usage` warnings.
  - Sources: A.
- **P3-63 | Suggestion | 45 | URL registry (Phase 6)**
  - Issue: `code.claude.com/docs/en/whats-new` stops at Week 37, 11 weeks behind; prior S-074 was done, and the gap is back. The effective-context-engineering and trustworthy-agents rows cross 90 days on 2026-12-01.
  - Fix: treat the raw CHANGELOG as the sole primary source and record the staleness. Re-verify the two rows.
  - Sources: A.

Skills, workflow and meta (E1):

- **P3-64 | Suggestion | 70 | `skills/sandbox/SKILL.md:139-168`; `templates/container-entrypoint.sh:41-51`; relative pointers in `rules/*.md` (21), `CLAUDE.md:32`, `post-compact-context.md:22`, `skills/plan-mission/references/brief-structure.md:44`**
  - Issue: sandbox cannot run a mission brief as designed. The profile stages CLAUDE.md, rules, hooks and templates but excludes `docs/` (verified :164-168). The fresh clone lacks `plans/`, which brief-structure.md:104 gitignores. TASK_PROMPT holds only the README text. Every rule pointer is relative (`docs/reference/...`; 21 occurrences, 0 absolute; verified), so in the container they point nowhere.
  - Fix: stage `~/.claude/docs/reference/` into the profile. Mount `plans/<name>/` read-only and point TASK_PROMPT at it. Rewrite the pointers as `~/.claude/docs/reference/<name>.md` (one sed, including brief-structure.md:44).
  - Sources: F (Critical, downgraded; record R1), E1 (sandbox Warning 85, cross-skill C3).
  - Scope note: sandbox has 0 recorded uses, and real briefs already write the absolute path.
- **P3-65 | Suggestion | 70 | `skills/video-downloader/scripts/download_video.py:115,163`; `SKILL.md:10,21,89,93,95`**
  - Issue: the script defaults to `/mnt/user-data/outputs` (a claude.ai sandbox path) while SKILL.md and the consent prompt promise `~/Downloads/`. :89 and :95 ("auto-installs") contradict the ask-first gate at :12-13. Verified. 0 uses.
  - Fix: set the default to `os.path.expanduser("~/Downloads")`. Delete :89 and :95.
  - Sources: E1.
- **P3-66 | Suggestion | 65 | `skills/forge-app/SKILL.md:38-40`**
  - Issue: "configured globally in `~/.claude/.mcp.json`" is false. That file is project scope for ~/.claude only, and `forge` is disabled there (`.claude/settings.local.json`). User scope (`~/.claude.json`) has only `serena`. Verified. 0 uses.
  - Fix: correct the sentence. User-run: `claude mcp add --scope user --transport http forge https://mcp.atlassian.com/v1/forge/mcp`.
  - Sources: E1.
  - Tags: `[user-decision: product]` (MCP add only).
- **P3-67 | Suggestion | 65 | `skills/explore/SKILL.md:5,25-26,48`**
  - Issue: `context: fork` without `background: false`. Per skills.md, a forked skill runs in the background and cannot see the conversation, so Step 0 ("Supplement or regenerate?") and Setup 6 ("ask before cloning more") have no one to answer. The self-improve skill sets `background: false` for exactly this. The doc semantic is MEDIUM (not observed).
  - Fix: take the choices from `$ARGUMENTS` with safe defaults (supplement; no extra clones), or add `background: false`.
  - Sources: E1.
- **P3-68 | Suggestion | 70 | `skills/issue-queue/references/config.md:11-12`; `hook-contract.md:4-5`**
  - Issue: the binding source `plans/issue-queue-shared-driver/decisions.md` is in gitignored `plans/`, so the D3/D4/D10/D12 references do not resolve on a fresh clone.
  - Fix: move it to `docs/issue-queue/decisions.md`, or inline the contract text.
  - Sources: E1.
- **P3-69 | Suggestion | 60 | `skills/issue-queue/SKILL.md:121`**
  - Issue: the exit-2 row omits the most common cause, the planner's own `PLAN-MISSION: blocked`.
  - Fix: add "planner said blocked: read the plan log's PLAN-MISSION line".
  - Sources: E1.
- **P3-70 | Suggestion | 55 | `skills/issue-queue/SKILL.md:8-9,59`**
  - Issue: a bare "resume" trigger collides with the self-improve and plan-mission progress files.
  - Fix: trigger on "resume the queue".
  - Sources: E1.
- **P3-71 | Suggestion | 40 | `skills/issue-queue/SKILL.md:30-31,70,110-111`; `config.md:13-36`; `hook-contract.md:168-183`**
  - Issue: one-time migration roster and rollback text sits in a global skill, the load threshold of 12 is hard-coded, and the paths hard-code `.claude/mission-logs/`.
  - Fix: move the roster to project READMEs and the rollback to the issue-queue agent note. Let the README set the threshold. Use `$LOG_DIR`.
  - Sources: E1.
- **P3-72 | Suggestion | 60 | `skills/code-review/SKILL.md:31-35,43-47`**
  - Issue: the staged-review checkpoint key ignores the staged content, so a changed staged set resumes stale findings.
  - Fix: add `diff_sha` (`git diff --cached | shasum | cut -c1-8`) to the header.
  - Sources: E1.
- **P3-73 | Suggestion | 50 | `skills/code-review/SKILL.md:248-259,293,302`**
  - Issue: one scorer per file with no cap, and "After the final report" contradicts "at the top".
  - Fix: batch files with fewer than 5 findings and cap at 20 concurrent. Delete "After the final report,".
  - Sources: E1.
- **P3-74 | Suggestion | 40 | `skills/code-review/references/checklists.md:19-20`; `scoring-rubric.md:40-41`; `SKILL.md:134-139,159-161`**
  - Issue: the complexity thresholds restate code-principles and miss three of its limits. The rubric paraphrases pr-workflow. Split is a fixed ~128k trigger, against prompting-quality.md:40-42 ("split on evidence"). There is no "report every finding" sentence.
  - Fix: point the thresholds to code-principles. Quote pr-workflow. "Split when a recall probe degrades; default ~128k for Sonnet reviewers." Add to Step 2 "Report every finding, including low-severity and uncertain ones; Step 4 filters."
  - Sources: E1, C (C7, C13). Record R13.
- **P3-75 | Suggestion | 70 | `skills/plan-mission/SKILL.md:287-288,378-379`**
  - Issue: the Opus brevity lines' output shapes drop fields the phases require. Phase 3 needs options, trade-offs and rejected alternatives; Phase 5 needs batches, agent type and interface contracts.
  - Fix: make each shape the union of what the phase needs (G's wording).
  - Sources: G (W2).
- **P3-76 | Suggestion | 50 | `skills/plan-mission/SKILL.md:444`**
  - Issue: Phase 8 "Report results" has no output shape.
  - Fix: "one line per checklist item: `[x]`/`[ ]` + command + result; no prose before or after".
  - Sources: G (W1).
- **P3-77 | Suggestion | 70 | `skills/plan-mission/references/brief-structure.md:104`**
  - Issue: the unconditional "Ensure `plans/` and `.claude/` are in `.gitignore`" has drifted from SKILL.md:423-425 ("unless the project already tracks them").
  - Fix: "Apply SKILL.md Phase 7's .gitignore rule".
  - Sources: E1.
- **P3-78 | Suggestion | 60 | `skills/plan-mission/SKILL.md:67-69,149-175`**
  - Issue: unattended resume compares the progress file's source, but the template does not record one.
  - Fix: add a `source:` line to the template.
  - Sources: E1.
- **P3-79 | Suggestion | 55 | `skills/plan-mission/SKILL.md` (502 lines)**
  - Issue: the most-used skill is over 500 lines.
  - Fix: move Unattended mode (27-124) and the Phase 8/Rules tail (427-502) to `references/`, targeting ≤300 lines.
  - Sources: H.
- **P3-80 | Suggestion | 45 | `skills/plan-mission/SKILL.md:188-191,455-458,499`**
  - Issue: staleness uses commit time, which fails for an uncommitted explore overview. The toggle is given twice with different arguments. The pointer names "its open evidence question", which was removed. Staleness rules also diverge from explore.
  - Fix: add an mtime fallback, keep one toggle line, drop the phrase, and adopt one staleness rule.
  - Sources: E1 (incl. C5).
- **P3-81 | Suggestion | 70 | `skills/upgrade-deps/SKILL.md:338`**
  - Issue: "Lockfile updated and committed?" is unreachable, because the skill never commits, so the check recurs and burns the 4-iteration budget. Verified.
  - Fix: "Lockfile regenerated and consistent with the manifest (uncommitted is expected)".
  - Sources: E1.
- **P3-82 | Suggestion | 45 | `skills/upgrade-deps/SKILL.md:14,57,196-207`; `references/ts6-migration.md:62-81`**
  - Issue: a handoff leaves an empty branch behind, the ts6 suggestion has no report slot, the monorepo section is misplaced, and the routing line sits above the H1.
  - Fix: apply E1's four fixes.
  - Sources: E1.
- **P3-83 | Suggestion | 60 | `skills/review-pr/SKILL.md:59-62,75,253,290-293`**
  - Issue: the checkpoint name is keyed on the PR head_sha while code-review keys on local HEAD, which orphans files. A 5xx retry of `POST …/reviews` breaks retry-idempotency (it may duplicate the pending review).
  - Fix: pass the key explicitly. Before retrying, `GET …/reviews` and treat an existing PENDING review as success.
  - Sources: E1.
- **P3-84 | Suggestion | 50 | `skills/review-pr/SKILL.md:62,143`; `skills/sandbox/SKILL.md:79-83,173-178`**
  - Issue: the fixed `/tmp/review-pr-findings.md` path collides across PRs, and sandbox's `docker build` sits inside a single Bash call capped at 10 minutes.
  - Fix: key the path per PR. Run the build in its own background call.
  - Sources: E1.
- **P3-85 | Suggestion | 50 | `skills/commit/SKILL.md:13,21-26,37`**
  - Issue: "Body is optional" weakens commits.md (verified). `git diff --stat HEAD` mixes staged and unstaged changes. The heredoc template has no `Co-Authored-By` line. There is no pre-commit-failure branch. 0 recorded uses: E1's "commit path for every session" is wrong.
  - Fix: apply E1's four fixes.
  - Sources: E1.
- **P3-86 | Suggestion | 50 | `skills/webapp-testing/SKILL.md:12,20,32,48,77`; `skills/video-downloader/SKILL.md:18-86`**
  - Issue: bundled scripts are called by relative paths. `pip install` fails under PEP 668. `/tmp` is hard-coded.
  - Fix: use `${CLAUDE_SKILL_DIR}/scripts/...`, uv/pipx, and the scratchpad.
  - Sources: E1 (C2).
- **P3-87 | Suggestion | 60 | `skills/changelog-generator/SKILL.md:21,38,87-89,98`**
  - Issue: refactor/style commits are filtered out in Phase 2 and then promoted in Phase 4. There is no path for a repo without tags, no bullet-to-commit check, and "append" means prepend.
  - Fix: apply E1's fixes.
  - Sources: E1.
- **P3-88 | Suggestion | 45 | `skills/fix/SKILL.md:69`; `skills/explore/SKILL.md:57,105`; `skills/file-organizer/SKILL.md:64,100-104`**
  - Issue: `.js` routes to typescript-pro. explore leaves subagent_type unstated and has no index slot. file-organizer has no resume from its log.
  - Fix: apply E1's fixes.
  - Sources: E1.
- **P3-89 | Suggestion | 40 | `skills/review-pr/SKILL.md:291`; `skills/explore/SKILL.md:51`**
  - Issue: both restate retry-idempotency.md, which is path-scoped and not loaded when the skills run.
  - Fix: "Read `~/.claude/rules/retry-idempotency.md`" instead of the restatement.
  - Sources: E1 (C6).

Skills, scaffolding (E2):

- **P3-90 | Suggestion | 70 | `skills/i18n-setup/SKILL.md:89-90`; `payments-setup/SKILL.md:92`; `analytics-setup/SKILL.md:200`; `brand-knowvah/references/react-app-path.md:72-81`**
  - Issue: version pins rot within weeks, for the second consecutive run: i18next, react-i18next and @anthropic-ai/sdk are each a major behind; stripe and posthog-js are stale.
  - Fix: adopt testing-setup's "pick `<V>` via `npm view`, record it" pattern everywhere.
  - Sources: E2 (X7).
- **P3-91 | Suggestion | 65 | `skills/_shared/progress-protocol.md:18,44-49`; `project-bootstrap/SKILL.md:127`; resume stubs in testing:40, i18n:19, powerpoint:25, brand:28, react-app-path.md:6; `payments-setup/SKILL.md:199-206`**
  - Issue: bootstrap uses `## Sub-skills` while the protocol looks for `## Steps`. "Skip Steps 1–2" skips checklisted install steps. Step 1b and payments 7b have no checklist ids.
  - Fix: rename to `## Steps`. Resume stubs: "skip Step 1 (inputs); jump to the first unchecked id". Give every step an id.
  - Sources: E2 (bootstrap, i18n, powerpoint, brand, payments, _shared, X8).
- **P3-92 | Suggestion | 65 | `skills/_shared/progress-protocol.md:51-56`**
  - Issue: the smoke agents wrote files through shell heredocs, so the complexity hook never ran.
  - Fix: add "write files with Write/Edit, never shell heredocs".
  - Sources: E2.
- **P3-93 | Suggestion | 60 | `skills/project-bootstrap/SKILL.md:105-113,143-168`**
  - Issue: there is no subagent contract (the smoke run spawned 7 Sonnet subagents unprompted). analytics Step 3's mid-run approval is unstated.
  - Fix: document one Sonnet subagent per sub-skill (inputs, write-set, verify; the orchestrator re-runs verify). Pre-collect or pause for the event plan.
  - Sources: E2.
- **P3-94 | Suggestion | 70 | `skills/testing-setup/test/helpers/db.ts:80`; `SKILL.md:397-411` + 7 templates; `config/vitest.config.ts`**
  - Issue: `@example.com` test users trip payments' admin-domain trigger. `SELF`/`env` from `cloudflare:test` are deprecated. A pg-cloudflare socket-close filter is needed.
  - Fix: use `@users.test`, migrate to `cloudflare:workers`, and ship the ADAPT filter (comment-gated).
  - Sources: E2.
- **P3-95 | Suggestion | 70 | `skills/compliance-setup/SKILL.md:105,112,190-206,350,411,413-414,450,454`; `migrations/002_user_feedback.sql:6`**
  - Issue: several compliance-setup defects.
    - The untested sbom_cron/audit/hard-delete code makes `COVERAGE_ENFORCE=1` fail CI on a fresh scaffold.
    - "Do not modify the SQL" sits beside ADAPT, and the migration hard-codes an FK to `polls`.
    - The consent test is described as a cookie; consent is actually a column.
    - Readiness cites R2 export URLs, but export is inline JSON.
    - The skill hand-translates locales instead of using the translate script.
  - Fix: ship `sbom_cron.test.ts` and a 3f template. Make the FK optional and drop "do not modify". Ship a consent-gate template test. Replace the readiness lines. Use `npm run translate`.
  - Sources: E2.
- **P3-96 | Suggestion | 70 | `skills/payments-setup/SKILL.md:345-348,377-381,395-396`**
  - Issue: the local-dev recipe cannot reach the Worker (bindings come from `.dev.vars`), and top-level `ENVIRONMENT="production"` makes `createStripeClient` throw under `wrangler dev`. Tests live in `src/routes/` while siblings use `test/`.
  - Fix: use `.dev.vars` with `ENVIRONMENT=development`, or move ENVIRONMENT under `[env.production.vars]`. Move the tests to `test/routes/`.
  - Sources: E2.
- **P3-97 | Suggestion | 60 | `skills/analytics-setup/SKILL.md:198-203,327-328,347-351,405`; `frontend/AnalyticsContext.tsx:84-88`**
  - Issue: the identify test needs jsdom, which testing-setup does not set up. A stale `.catch(() => {})` sentence remains. The `api_error` event sends the full URL with its query string to a third party. The Termly poll is unbounded. `npm install` runs in the repo root instead of `ui/`.
  - Fix: apply E2's fixes (send the pathname only; cap the poll at about 50 attempts).
  - Sources: E2.
- **P3-98 | Suggestion | 55 | `skills/*-setup/SKILL.md:9` (uniform routing line); `analytics-setup/SKILL.md:114-165`**
  - Issue: every setup skill carries the same prose routing line. Only analytics Step 3 and bootstrap Step 4 need judgment. auth and payments are `disable-model-invocation: true`, so frontmatter `model:` would apply when they are invoked.
  - Fix: add `model: sonnet` frontmatter where uniform and delete the line. Override only analytics Step 3.
  - Sources: E2 (X9, analytics), G (S6).
- **P3-99 | Suggestion | 55 | `skills/auth-setup/SKILL.md:3,15,458-473` (500 lines); payments 497, analytics 472, testing 472, compliance 464**
  - Issue: these skills sit at the size ceiling, so every fix must be net-zero. Rollback says "no data migration" despite Step 3's schema change. "Stateless OAuth state" is stale.
  - Fix: extract Operational Readiness and the test-case lists to `references/`. State the down-migration. Drop "stateless".
  - Sources: E2 (auth, X10).
- **P3-100 | Suggestion | 65 | `skills/brand-knowvah/references/react-app-path.md:88-93,358`; `ui/ThemeContext.tsx:43,49,55,104-119`**
  - Issue: unguarded `localStorage` crashes the provider in private browsing, although readiness lists that as a handled failure mode. The `index.css` target is ambiguous. 0 uses.
  - Fix: ship a `safeGet`/`safeSet` helper. Name `ui/src/index.css`.
  - Sources: E2.
- **P3-101 | Suggestion | 45 | `skills/brand-knowvah/SKILL.md:28`; `references/vitepress-docs-site.md:168-196,215`; `react-app-path.md:369`**
  - Issue: resume does not record the project type, "Open a PR" is used as a verify step, the summary header has the wrong skill name, and the Playwright install is assumed.
  - Fix: apply E2's fixes.
  - Sources: E2.
- **P3-102 | Suggestion | 60 | `skills/powerpoint-addin-setup/SKILL.md:299-311,319`**
  - Issue: the readiness SLI claims manifest validation, but no step validates the manifest.
  - Fix: add `npx office-addin-manifest validate ui/addin/manifest.xml` to Step 12.
  - Sources: E2.
- **P3-103 | Suggestion | 45 | `skills/_shared/progress-protocol.md:11,34`**
  - Issue: `repo_root` requires git, so a non-git directory discards the progress file on every run.
  - Fix: require `git init` first, or store `pwd`.
  - Sources: E2.

Cost and routing decisions:

- **P3-104 | Suggestion | 60 | `evals/run_evals.py:121-148,169-185`**
  - Issue: the eval harness parses only `name`/`model` and passes no `--effort`, so code-reviewer, debugger and security-auditor (`effort: high`) are evaluated at medium. Verified (no `effort` in the file).
  - Fix: parse `effort` and pass `--effort <level>`.
  - Sources: B (item 2). Related: F057.
- **P3-105 | Suggestion | 45 | issue-queue policy default; plan-mission unattended mode**
  - Issue: there is no "finish the whole task" instruction. The Opus 5.5 and Fable 5.2 guides document text-only `end_turn` stops partway through long runs. Not observed here.
  - Fix: add the guides' "Finishing work" paragraph and a capped (2-3) continue nudge. Measure.
  - Sources: B (item 3), C (C6, Opus 5.5 part).
- **P3-106 | Suggestion | 45 | `skills/issue-queue/scripts/lib/env.sh:199`; `references/config.md:24`**
  - Issue: `REVIEW_MODEL` defaults to `$EXEC_MODEL` (fable, $8/$40). Opus 5.5 is half the price and reports strong code review.
  - Fix: consider defaulting to `opus`.
  - Sources: B (item 7).
  - Tags: `[user-decision: product]`.
- **P3-107 | Suggestion | 30 | `skills/{auth,payments,testing,analytics,compliance}-setup`**
  - Issue: H proposes archiving these five skills (0 direct uses, about 92 KB). They run through project-bootstrap (5 uses), and E2 rates all five KEEP.
  - Fix: owner decides. If kept, P3-99's extraction covers H's split option.
  - Sources: H, E2. Record R14.
  - Tags: `[user-decision: product]`.

### Note

Each Note carries the inline comment it would add.

- **P3-108 | Note | 35 | `rules/lsp.md:9,31-35`**
  - Issue: Serena-only navigate-and-edit sessions may never trigger path-scoped rules, which load on Read/Write/Edit. This is an inference; the docs do not mention MCP tools.
  - Comment: `<!-- Code review: path-scoped rules load on Read/Write/Edit; Serena-only edits may skip them. Revisit if an InstructionsLoaded probe shows no load after replace_symbol_body. -->`
  - Sources: F.
- **P3-109 | Note | 30 | `rules/memory.md` or `post-compact-context.md`**
  - Issue: idle compaction (2.1.299) compacts conversations over 200K tokens after about 54 minutes idle, firing the `compact` SessionStart hook without user action.
  - Comment: `<!-- Code review: idle compaction can fire during long autonomous waits. Revisit if a mission loses state across an idle period. -->`
  - Sources: A.
- **P3-110 | Note | 30 | `rules/diagrams.md:4`**
  - Issue: `**/*.md` makes the rule effectively unscoped (sessions read `.agent-notes/*.md` first), but it is lost after compaction until the next .md read.
  - Comment: `<!-- Code review: paths **/*.md loads on any note read; lost after compaction. Revisit if diagrams drawn in chat ignore this rule. -->`
  - Sources: F.
- **P3-111 | Note | 40 | `skills/code-review`, `review-pr`, `plan-mission`, `upgrade-deps` (checkpoint conventions)**
  - Issue: four checkpoint conventions: a keyed /tmp path, a fixed /tmp path, and repo-root progress files with and without a source field.
  - Comment: `<!-- Code review: checkpoint keying differs per skill. Revisit if two concurrent runs of different skills collide. -->`
  - Sources: E1 (C4).
- **P3-112 | Note | 40 | `skills/testing-setup/SKILL.md` Step 3**
  - Issue: npm 11.5.2 crashed resolving vitest 5 with the plugin; CI needed npm 12.2.0.
  - Comment: `<!-- Code review: npm 11.5.2 fails on vitest 5 + @cloudflare/vitest-plugin. Revisit when the pinned npm in CI changes. -->`
  - Sources: E2.

### Positive (not scored)

- D: prior-run settings fixes are in place. PostCompact moved to the SessionStart `compact` matcher; dead Grep rules removed; toggle-on and quality-gate de-allowed; no `Write(`/`MultiEdit(` in settings.json or the template.
- E1: every 2026-10-08 self-improve Warning is fixed. issue-queue's exit codes, config lint and hook contract match the code, and "a mission's claims are not evidence" is backed by real checks.
- E2: 30+ prior scaffolding findings are verified fixed (OAuth state binding, Stripe guards, logger, consent withdrawal, and others).
- C/G: aligned or better than research on C7 (find-then-filter review), C8 (tooling-enforced rules), C9, C14 (Opus brevity lines) and C15 (no ownership sentence; scope rule).
- B: fleet drift check is clean (no deprecated or pinned model IDs); the MEASURE signals were measured this cycle.

---

## 2. Dropped / superseded

| Item | Source | Score | Reason |
|---|---|---:|---|
| Undated `.agent-notes/self-improve-phase1-*.md` are duplicates; delete | H | 0 | False positive. Orchestrator correction verified: mtimes are 2026-11-30 17:56-18:04, this run's outputs (decisions.md #5). |
| F Critical: relative pointers make the STOP rules unreachable everywhere | F | — | Superseded by P3-64 at Suggestion. Real briefs (dot-engine-1612 async-api README:22, diagrams-for-office README:3) already write `~/.claude/docs/reference/...`, and no knowvah repo has its own `docs/reference/`. Record R1. |
| `SubagentStart` additionalContext to point "blank" subagents at rules | D | 20 | Premise false (P3-04): subagents already get CLAUDE.md and unscoped rules, and CLAUDE.md:52 already points at `.agent-notes/`. Record R9. |
| `/doctor prompt-audit` reference is dead; delete | H | — | Superseded by S-032: the command exists (F); a headless timeout does not make it dead. Only `(T42)` is dropped. Record R11b. |
| Model-specific instruction branches should be avoided (MS devblog) | C12 | 10 | Tier 3, no experiments, vs Tier 1 per-model guides. Rule wins (record R12b). |
| C8 optional line "spend prose on rules that oppose defaults; enforce checkable rules with hooks" | C | 20 | Config is already better (architecture.md:27-35, hook-enforced limits). The line adds resident tokens with no identified failure. |
| C9 instruction-surface precedence | C | — | Aligned; no change proposed. |
| `skills/doc-docx/SKILL.md:147` "Final verification" | C | 15 | Skill is git-ignored (vendored); low; not in audit scope. |
| B7 Fable 5.2 API vs CLI default effort split | B | 15 | Informational; no config target (P3-02 covers the CLI side). |
| B8 Fable 5.2 API breaking changes; B9 sampling params removed in API 2026-10-21; B10 / A Opus 4.8 fast mode removed | A, B | 0 | Grep found no hits in config; no action. |
| B item 5 (per-message effort, compaction, inline tools betas), item 6 / A `autoCompactWindow` | A, B | 15 | Applicability LOW; no current consumer. |
| `evals/run_evals.py:33` names `claude-haiku-4-5-20251001` | B | 10 | Model still Active; watch only. |
| `code-review-tasks.md` stale `[ ]` boxes | B | — | Phase 0 reconcile already handled (151/163). |
| A Notes: denyInsteadOfPrompting, Code Mode, /run and /verify, MCP skills/tasks, MCP v1 removal (folded into S-154), MCP description cap, `mcp add-json`, compaction re-attach, on-demand size limit, subagent lifecycle `/tasks`, `subagentStatusLine` removed, Agent Skills donation, Read `allow_large`, `ultrathink`, skill `model:` 2.1.330, hook semantic changes | A | 0-20 | Each checked by A: no config impact or no action. Hook semantics verified compatible. |
| A carry-forward `experimental.cacheTtl` per-agent | A | 15 | No measured need; S-150 tracks the frontmatter knobs. |
| D: autonomous template lacks `git push` / remote verbs | D | 20 | Unverified; D says to check that the driver pushes another way first. |
| D: MCP gap review (github/forge disabled here) | D | 15 | No action proposed. The forge part is P3-66. |
| `/usage` "Trim ~/git/knowvah/*-queue/CLAUDE.md" | builtin | — | Outside ~/.claude scope; belongs to those repos. |
| X observation: registry row regex needs `\s+` | X | — | Phase 6 procedure note, not a config finding. |
| NIST optional: note "revision tied to White House AI Action Plan" | C | 20 | No drift condition triggered; summarizer-mediated wording (LOW). |
| E2 `lint-staged` ESLint (prior Note), i18n locale counts, powerpoint XML-vs-unified, compliance WebSearch | E2 | 25-30 | Kept only as part of P3-90..P3-103 where they fit. Standalone they are low and pre-noted; not listed separately. |
| F Note: typescript-pro bare `testing.md` refs | F | — | Superseded by P3-43. |
| F Note: remaining isolation gaps (auto memory not loaded into subagents) | F | — | Informational; folded into P3-04's wording. |
| G: brevity check — CLAUDE.md:6 pass | G | — | Pass; no finding. |

---

## 3. Contradiction-resolution records

- **R1 — F Critical vs evidence on pointer reachability.**
  - F said 23 relative `docs/reference/` pointers make the protocol unreachable outside ~/.claude and in /sandbox.
  - Re-read: 21 relative and 0 absolute in rules/CLAUDE.md/post-compact (grep). The sandbox profile excludes `docs/` (`sandbox/SKILL.md:164-168`).
  - But two real generated briefs use `~/.claude/docs/reference/autonomous-execution.md`, so the model resolves the base. No queue repo has a shadowing `docs/reference/`, and sandbox has 0 uses.
  - Resolution: real defect, not Critical; score 70 (Suggestion), merged with E1's sandbox Warning as P3-64.
- **R2 — F vs `rules/parallelism.md:46-47` on subagent context.**
  - The evidence F cites is the sub-agents doc ("CLAUDE.md files (unless omitted)") and its own context. Independently, this Phase 3 subagent's context contains CLAUDE.md and all 18 unscoped rules as "Contents of ~/.claude/rules/…" blocks, and `rules/diagrams.md` (path-scoped) appeared only after this agent read a `.md` file.
  - Resolution: F is right; the rule is false. Confidence HIGH for general-purpose subagents (two independent direct observations plus a Tier 1 doc). MEDIUM-HIGH for custom `agents/*.md` types (doc statement, not directly observed this run).
- **R3 — C1 (Tier 1, High evidence / High applicability) vs `rules/extended-thinking.md:13-19` (self-refine).**
  - Re-read: the rule already exempts Opus and scopes self-refine to architecture, security and test-plan deliverables.
  - The guides add that at `xhigh`/`max`, Sonnet 5.5's extra review rounds are redundant.
  - Tier: High/High, so research overrides the narrow part: scope self-refine to low/medium effort (P3-41).
  - C1's second claim (21/21 agents lack a check) is corrected by G's grep (19/21 have a Quality bar), and C1's rationale "subagents start blank" is wrong (R2). P3-42 keeps the fallback sentence at 50.
- **R4 — C2 (Tier 1, High/High) vs `rules/extended-thinking.md:8-11`** ("Request it explicitly").
  - Research overrides: effort is the primary lever (P3-10).
  - F's independent finding (the model cannot invoke thinking) agrees.
- **R5 — C5 a/b (Tier 1 + Tier 3, High/High) vs `rules/memory.md:9-10`** ("do not re-investigate").
  - Research overrides: notes are claims to verify (P3-09).
  - This run's own H finding (stale-duplicate notes that were in fact current) shows the failure mode in reverse: notes and claims need checking against source.
- **R5b — C5c (arxiv 2610.30571, single Tier 4 preprint) vs `rules/code-principles.md:77-78` and plan-mission:202** (docs treated as authority).
  - Medium evidence, High applicability (exact harness and model tested).
  - The rule holds; surfaced as `[frontier-lag]` P3-50 with the rule text, the finding and the case for re-evaluation.
  - The folder-layout part of G S2 does not depend on the preprint (it contradicts plan-mission:471-473), so it is fixed on its own in P3-31.
- **R6 — C3/B4 (Tier 1 Fable 5.2 guide, High/High) vs `rules/model-routing.md:52-57`** ("Encourage subagents"; overrides parallelism).
  - Research overrides (P3-11).
  - The block's other bullets (outcome over steps, audit claims, memory surface) are not contradicted and stay.
- **R7 — C6 (Tier 1 ×3, High/High) vs `docs/reference/autonomous-execution.md:122-133` and plan-mission:385-392.**
  - Research overrides: ordinary obstacles are diagnosed, not stopped on.
  - The repo's own issue-queue already encodes this (`execute.sh:76`).
  - P3-08 is tagged `[user-decision: product]` because it narrows when autonomous runs halt for a human.
- **R8 — C3/F (two "defaults" in parallelism.md:6 vs :53-55).**
  - Internal contradiction; Sonnet 5 literalism (Tier 1) makes it bite.
  - Resolution: :53 applies only after the :4-6 gate passes (P3-30).
- **R9 — D (SubagentStart to brief "blank" subagents) vs R2.**
  - D's premise comes from parallelism.md's false claim. Dropped (section 2).
- **R10 — F (CLAUDE.md:6 reaches subagents) vs the caller's "no trailing summary" contract.**
  - Re-read CLAUDE.md:5-6 and prompting-quality.md:68-69.
  - Both reach subagents, and CLAUDE.md is labelled as overriding.
  - Resolution: scope CLAUDE.md:6 to the main session (P3-35). C11's lead-with-outcome clause merges into the same edit (Tier 1, High/High; adds to the rule).
- **R11 — H (compress diagnosis "Scope of change") vs F verdict (drop it).**
  - Both reduce it; not a genuine conflict.
  - Compression keeps the "one shared primitive, say why" escape, which F's verdict would lose. H's rewrite wins (P3-38).
- **R11b — H (delete `/doctor prompt-audit` line) vs F ("real, not a dead reference").**
  - F cites the memory docs.
  - The builtin note shows only a headless timeout (rc=124), which is an environment failure, not a missing command.
  - Resolution: keep the pointer, drop the stale `(T42)` task ID, and run it interactively (S-032).
- **R12 — C4 (Tier 1 Fable 5.2: "never" is absolute) vs `rules/prompting-quality.md:7-11`** (never as a generic keyword).
  - High evidence. Applicability High for Fable-executed queue runs; the main session is Opus.
  - Research overrides by addition (one clause), but impact is low, so score 45 (P3-49).
  - Rule usage is already aligned (security.md and error-handling.md use "never" for true absolutes).
- **R12b — C12 MS devblog (Tier 3, no experiments; "avoid model-specific branches") vs `rules/model-routing.md:36-62` per-model blocks.**
  - Low evidence against Tier 1 per-model guides. Rule wins; dropped.
  - Kept caveat: the blocks need per-release re-audit (P3-11, S-032).
- **R13 — C13 (Opus 5 guide, Tier 1, consistent to 1M) vs `skills/code-review/SKILL.md:159-161` fixed ~128k split.**
  - The 128k figure traces to preprint 2607.19257 (Tier 4) and applies to Sonnet reviewers, for which no Tier 1 long-context claim exists.
  - Medium evidence for changing it, so the rule ("split on evidence") holds. The skill should cite its reason and default (P3-74), not drop the split.
- **R14 — H (archive the 5 setup skills, 0 uses) vs E2 (KEEP all).**
  - `/skill-doctor` counts Skill-tool invocations. project-bootstrap (5 uses) runs these sub-skills by reading their SKILL.md, so "0 uses" undercounts.
  - H's premise is weak; kept as a product decision at 30 (P3-107).
- **R15 — C (effort defaults: "Sonnet 5.5 high, Fable 5.2 high", API) vs `rules/model-routing.md:24-25`** ("5.5 models default to medium in Claude Code").
  - B verified against Tier 1: CLI default medium, API default high.
  - The rule is correct for Claude Code; no change beyond adding Fable 5.2 (P3-01).

---

## 4. Carried-forward prior items (code-review-tasks.md, reconciled today)

Pending:

- **S-020 | Suggestion | 40 | `settings.json` PostToolUse**
  - Issue: check-frontmatter and check-complexity spawn on every Write/Edit; the hook `if` field is unused.
  - Fix: add `if` globs, keeping the script-side guards.
  - Merged: A carry-forward (hook `if`).
  - Tags: `[user-decision: permissions]`.
- **S-139 | Suggestion | 60 | `docs/fleet/charter.md:41`; `hooks/quality-gate.sh:204`**
  - Issue: the rules cap is 2020 lines vs 1180 actual.
  - Fix: execute T43 and ratchet to ceil(1180×1.05)=1239, or re-measure after P3-33..P3-40 trims and ratchet then.
  - Merged: F Warning (line cap).
- **S-154 | Note | 30 | MCP**
  - Issue: confirm serena connects after the protocol-negotiation default (2.1.292) and the v1 MCP client removal (2.1.323; `MCP_SDK_GENERATION=v1` is now compat mode).
  - Fix: run `/mcp` once.
  - Comment: `<!-- Code review: MCP client v2 only since 2.1.323. Revisit if serena fails to connect after an upgrade. -->`
  - Merged: A MCP breaking-change Note.
- **F057 | Suggestion | 45 | `evals/results.jsonl`, `evals/cases/`**
  - Issue: single stale data point; no typescript-pro or backend case; the security-auditor plan-mode failure is unfixed.
  - Fix: re-run once and add cases. Related: P3-104 (effort fidelity).
- **F133 | Suggestion | 25 | code-review as a local plugin**
  - Issue: `claude plugin eval` pilot not run.
  - Fix: deferred spike; unchanged. Interacts with P3-12 (rename decision).

Partial:

- **S-016 | Suggestion | 50 | `hooks/session-start.sh`**
  - Issue: the only hook suite still without tests.
  - Fix: add a test.
- **S-032 | Suggestion | 45 | `rules/model-routing.md:36-40`**
  - Issue: the validation basis is labelled, but `/doctor prompt-audit` has never completed (it timed out headless twice this run).
  - Fix: run it interactively. Replace `Re-audit: /doctor prompt-audit (T42)` with `Re-audit: /doctor prompt-audit (interactive)`. Cite `prompting-claude-opus-5-5` alongside the Opus 5 guide (which says Opus 5 patterns remain a reasonable start).
  - Merged: B5, H (T42 line), G gap, builtin. Record R11b.
- **S-036 | Warning | 80 | `~/.claude/.claude/settings.json` (== settings.autonomous.json), `.claude/mission-active` (mtime 2026-11-30 10:38)**
  - Issue: every session in this repo runs the autonomous profile. Allows are a union, so it widens to bare `Edit(./**)`, bare `WebFetch`, `npm/npx/pnpm/sed/awk/jq:*`, `claude -p:*` and docker build. The deny list blocks settings edits here, which is why decisions.md #4 holds settings changes for the user. The marker was re-touched today, so a toggle `on` ran today.
  - Fix: `~/.claude/hooks/autonomous-toggle.sh off ~/.claude` after the queue runs. Make the issue-queue driver call `off` in its exit trap. Fix the restored backup per P3-06.
  - Merged: D Warning (consequence of autonomous mode left on).
  - Tags: `[user-decision: permissions]`.
- **S-150 | Suggestion | 35 | agent frontmatter**
  - Issue: `omitClaudeMd` is unmeasured; `maxTurns` is applied to no live agent; `isolation: worktree` is unused.
  - Fix: decide per knob. Worktree isolation is safer since 2.1.325-327 (worktree subagents refuse shared-branch rewrites).
  - Merged: A carry-forward (omitClaudeMd, maxTurns) and A worktree Note. P3-04 makes `omitClaudeMd` relevant: CLAUDE.md does load into subagents.
- **S-151 | Suggestion | 60 | session listing cost; `skills/{changelog-generator,doc-docx,doc-pptx,fix,forge-app,sandbox,video-downloader,webapp-testing}`; plugin `claude-code-setup`**
  - Issue: 8 listed skills have never been used, plus 1 plugin skill; together about 1,030 tokens per turn across about 16k requests/7d (cache-read priced). LSP plugins csharp, jdtls and rust-analyzer have gone unused for 143 days.
  - Fix: add `disable-model-invocation: true`, which keeps the skills user-invokable at no listing cost, or disable them in `/skills`. Disable the claude-code-setup plugin. Consider `skillOverrides: name-only`.
  - Merged: H Warning (never-used listed skills) and builtin `/skill-doctor`.
  - Tags: `[user-decision: product]`.
- **F101 | Suggestion | 60 | `hooks/edit-counter.py`**
  - Issue: the hook claims to enforce the "same location edited 3 times" STOP condition, but it is wired nowhere: not in settings.json, the template or `.claude/settings*.json` (verified by grep; only autonomous-toggle.sh:17 mentions it).
  - Fix: add `python3 ~/.claude/hooks/edit-counter.py` to the template's PostToolUse `Write|Edit|MultiEdit` matcher (it self-gates on the marker), or delete the hook and its tests.
  - Merged: D Warning (edit-counter unwired).
  - Tags: `[user-decision: permissions]`.
- **F043 | Suggestion | 40 | `scripts/git-hooks/pre-commit`**
  - Issue: inactive because `core.hooksPath` is unset.
  - Fix: run `git config core.hooksPath scripts/git-hooks` (PF2). User-run.
  - Tags: `[user-decision: permissions]` (git hook wiring).

---

Counts (sections 1 and 4, Positives excluded): Critical 0 · Warning 26
(P3-01..P3-25 + S-036) · Suggestion 92 (P3-26..P3-107 = 82, plus S-020,
S-139, F057, F133, S-016, S-032, S-150, S-151, F101, F043) · Note 6
(P3-108..P3-112, S-154). Total 124.

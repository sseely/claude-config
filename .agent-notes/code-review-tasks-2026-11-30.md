# code-review-tasks-2026-11-30 — execution notes

## Observation: "H's compressed rewrites" for parallelism.md were never recorded
- **Context**: T2 (P3-34) was told to apply Agent H's compressed rewrites of
  the spawn-depth and resumption sections.
- **Finding**: `.agent-notes/self-improve-phase3.md` holds no such text for
  `rules/parallelism.md`; the P3-34 entry only says "apply H's compressed
  rewrites". The compression was written by hand.
- **Impact**: A task that cites "H's rewrites" may have nothing to apply;
  check the evidence file before planning around it.
- **Confidence**: High

## Observation: top-level `effortLevel` skips 5.5-era models only in user settings
- **Context**: T1 verified P3-02 against code.claude.com/docs/en/model-config
  (fetched 2026-11-30).
- **Finding**: `effortLevel` set at project, local or managed scope, or via
  `--settings`, applies to every model. Only the user-settings top-level key
  is skipped by 5.5-era models and Fable 5.2, which read `modelSettings`.
- **Impact**: P3-02b (post-flight, human-applied) concerns the user settings
  file, so the `modelSettings` key is the right fix there.
- **Confidence**: High

## Observation: session-start.sh has no compact branch
- **Context**: T12 wrote the S-016 tests for `hooks/session-start.sh`.
- **Finding**: post-compact-context.md is re-injected by a separate
  SessionStart `compact` hook entry in settings.json
  (`cat ~/.claude/post-compact-context.md`), not by the script. The script's
  only payload-driven branch is the resume/fork cache-expiry warning.
- **Impact**: tests of compact re-injection belong against the settings hook
  entry or the template, not the script.
- **Confidence**: High

## Observation: normalize-agents.py advertises `--check` but does not accept it
- **Context**: T11 needed an idempotency check after editing agent bodies.
- **Finding**: the docstring lists `[--root PATH] [--check]`, but argparse
  defines only `--root`; `--check` exits 2. A run rewrites files in place and
  prints `TOTAL <changed> <skipped> <clean>`.
- **Impact**: to check without writing, compare `git diff --stat` before and
  after a run. The old footer constants must stay while `agents-archive/`
  (not scanned) still carries the old sentence.
- **Confidence**: High

## Observation: an apostrophe inside "${var:-word}" breaks bash parsing
- **Context**: T14 wrote the driver gate's refusal text in
  `skills/issue-queue/scripts/lib/plan.sh`.
- **Finding**: `"${PLAN_GH_LOGIN:-the queue's gh account}"` makes bash treat
  the `'` as an opening quote; the file then fails to parse at a later line
  and every test fails at source time.
- **Impact**: keep apostrophes out of default words in double-quoted
  parameter expansions in the issue-queue libs.
- **Confidence**: High

## Observation: the e2e gh wrapper needs a case for every new driver gh call
- **Context**: T14 added `gh api graphql` to the pick/plan path.
- **Finding**: `tests/e2e_helpers.sh` replaces the generic gh stub with its
  own case statement. A gh call it does not answer returns nothing, and the
  fail-closed gate then refuses every pick, failing the e2e suites.
- **Impact**: add a wrapper case with any new driver gh call.
- **Confidence**: High

## Observation: ruff.toml does not include skills/
- **Context**: T25 linted `skills/video-downloader/scripts/`.
- **Finding**: `ruff.toml` has `include = ["hooks/**/*.py", "scripts/**/*.py",
  "evals/**/*.py"]`, so `ruff check skills/...` reports "No Python files
  found" and passes. `ruff check --isolated --select E,F,ANN,UP <files>`
  applies the repo's rule set to skill scripts.
- **Impact**: a directory-form ruff gate on skills/ proves nothing.
- **Confidence**: High

## Observation: /status is unavailable under `claude -p`; /usage works
- **Context**: T15 checked P3-62's headless commands on 2026-11-30.
- **Finding**: `claude -p "/status"` exits 0 with "/status isn't available in
  this environment."; `claude -p "/usage"` prints ranked contributor hints.
- **Impact**: the /status signal can only be checked interactively.
- **Confidence**: High

## Observation: npm 11.5.2 crashes installing vitest in a scratch dir
- **Context**: T26 ran logger.test.ts under /tmp.
- **Finding**: `npm install vitest@5.1.2` fails with `Cannot read properties
  of null (reading 'edgesOut')`; `npx vitest run` still works but uses the
  npx cache's vitest (4.1.12), not the pinned version.
- **Impact**: scratch test runs for scaffold templates are not on the pinned
  vitest until npm is upgraded.
- **Confidence**: High

## Observation: parallel scaffold scratch runs collide on default Docker ports
- **Context**: T29 and T31 ran template tests against Postgres at the same
  time, both on the template default port 55432.
- **Finding**: T31's `globalSetup` connected to T29's container (same
  dev/devpass/myapp credentials), applied its schema and ran `truncateAll()`
  there.
- **Impact**: give each parallel scratch run its own `TEST_PG_PORT` and
  `TEST_STRIPE_MOCK_PORT`, as `scripts/scaffold-smoke.sh` does.
- **Confidence**: High

## Observation: wrangler dev takes Worker bindings from .dev.vars, not the shell
- **Context**: T29 tested P3-96 on wrangler 4.169.1 in a /tmp Worker.
- **Finding**: a `.dev.vars` key overrides a same-named `[vars]` entry; a
  shell variable (`STRIPE_BASE_URL=… npx wrangler dev`) does not reach `env`.
- **Impact**: a scaffold recipe that passes Worker config through the shell
  is a no-op. Keep production-safe values in `[vars]` and override locally in
  `.dev.vars`.
- **Confidence**: High (controlled experiment)

## Observation: pnpm or `npx npm@12` installs where npm 11.5.2 crashes
- **Context**: scratch verification for T29–T31 and T34.
- **Finding**: `npm install` on npm 11.5.2 fails with `Cannot read properties
  of null (reading 'edgesOut')` for trees with vitest 5 and the Cloudflare
  plugin, but not for every tree (T33's plain install worked).
  `pnpm add`, `npx npm@12.2.3 install`, and
  `npm install --no-package-lock --legacy-peer-deps` (add `vite` and
  `@types/node` by hand) all work.
- **Impact**: scratch runs can use pinned versions without upgrading npm.
- **Confidence**: High

## Observation: office-addin-manifest validate rejects the "Both surfaces" manifest
- **Context**: T34 added the validator to powerpoint-addin-setup Step 12.
- **Finding**: version 3.0.1 accepts the template only with
  `PrimaryCommandSurface` and without the `AllFormFactors` /
  `PresentationContent` block. Its "product ID could not be parsed" message
  comes from the service failing to parse the file, not from the GUID.
- **Impact**: the Q6 = Both option generates an invalid manifest.
- **Confidence**: High for the bisect; Medium that a separate ContentApp
  manifest is the fix

## Observation: `claude plugin eval` loads a plugin skill but may never invoke it
- **Context**: T38 ran the F133 pilot on Claude Code 2.1.333.
- **Finding**: `claude plugin validate` does not read symlinked skill
  components (use a copy). In 4 with-skill runs on inline-pasted code the
  model answered directly and never called the skill, so the two-arm delta
  was 0.00. Judge output records votes only, not reasoning.
- **Impact**: a 0.00 delta means "skill not invoked", not "skill equals
  baseline". Check the skill-fired indicator before reading a delta.
- **Confidence**: Medium

## Observation: a background Bash call still defaults to a 10-minute timeout
- **Context**: T21 moved the sandbox image build to a background call; the
  T35 smoke ran in the background for 36 minutes with an explicit timeout.
- **Finding**: the tool's background `timeout` defaults to 600000 ms and caps
  at 7200000 ms. A foreground Python polling loop (≤ 10 minutes per call)
  keeps a headless turn alive while a background command runs.
- **Impact**: set the timeout explicitly on long background commands.
- **Confidence**: High

## Observation: eval cases need "reply directly" under plan permission mode
- **Context**: T37 re-ran the security-auditor eval case.
- **Finding**: `evals/run_evals.py` runs agents with `--permission-mode
  plan`, which produced plan-file output from an agent whose prompt has no
  plan wording. A case input that asks for a direct-text reply with no file
  writes removed it (one sample). `.agent-notes/T9-eval-harness-coverage.md`
  attributes that failure to the agent's own prompt; the file on disk does
  not support that.
- **Impact**: word new eval cases to forbid file and plan-file writes.
- **Confidence**: Medium

## Observation: the scaffold-smoke tsc step does not type-check tests
- **Context**: T35 smoke run on 2026-11-30 (17 files, 118 tests, green).
- **Finding**: the harness `tsconfig.json` includes `src` and `ui/src` only,
  so `npx tsc --noEmit` never sees `test/`. The bootstrap session's own notes
  (saved as `plans/code-review-tasks-2026-11-30/smoke-observations-2026-11-30.md`,
  gitignored) list five more observations, including an account purge that
  fails for users with coupon redemptions.
- **Impact**: a green smoke tsc says nothing about test-file types.
- **Confidence**: High

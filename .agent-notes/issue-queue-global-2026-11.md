# issue-queue: project skills → one global skill (2026-11-30)

## Observation: project queue files are not in git
- **Context**: Removing `.claude/skills/issue-queue/` from elk-engine, plantuml-engine, dot-engine
- **Finding**: None of the three skills, drivers, reports or tools are tracked. elk-engine's whole `.claude/` is untracked (not ignored); plantuml-engine ignores `.claude/` in `.gitignore`; dot-engine excludes the queue files one by one in `.git/info/exclude` (now including `.claude/issue-queue-custom/`). Deleting them cannot be undone with git.
- **Impact**: Back up before deleting or moving queue files in these repos (Phase 2 driver merge especially).
- **Confidence**: High

## Observation: driver header comments name the deleted skill path
- **Context**: Grep for `skills/issue-queue` after deletion
- **Finding**: `dot-engine/.claude/mission-driver.sh:13` and `elk-engine/.claude/mission-driver.sh:19` still say `.claude/skills/issue-queue/SKILL.md`. Left as-is; the Phase 2 shared driver replaces both files.
- **Impact**: Fix in Phase 2, not by editing live drivers.
- **Confidence**: High

## Observation: the elk fork queue's driver escapes `pgrep mission-driver`
- **Context**: Generalising the "drivers already running" check
- **Finding**: `elk-engine/.claude/elk-queue/driver.sh` (skill `issue-queue-elk`) is not named `mission-driver`, so the global skill's `pgrep -fl mission-driver` does not see it. elk-engine's README keeps its lock-file check.
- **Impact**: A shared driver in Phase 2 should use one discoverable process name or a lock registry.
- **Confidence**: High

## Observation: hook-tests gate fails on stale fixture paths (pre-existing)
- **Context**: Running `hooks/quality-gate.sh ~/.claude` before committing the skill
- **Finding**: `hooks/test_check_complexity.py:32-36` fixtures `~/git/knowvah/plantuml-ts/src/core/math/AsciiMath.ts` and `~/git/plantuml/LICENSE` do not exist on this machine, so `is_unowned-exact-match` and `is_unowned-prefix-match` fail with "fixture path missing". Unrelated to the skill change.
- **Impact**: Needs a dedicated fix (point fixtures at temp files or existing ignore-list paths); `hooks/complexity-ignore` also still names `~/git/plantuml-ts/...`.
- **Confidence**: High

## Observation: queue child sessions could write into plantuml-engine (fixed 2026-11-30)
- **Context**: Divergence scan for the shared-driver plan
- **Finding**: dot-engine and elk-engine `.claude/queue-settings.json` denied Edit/Write only on `~/git/knowvah/plantuml-ts/**`, not the renamed `plantuml-engine/**`. Added `plantuml-engine` twins (deny Edit/Write; elk also Read docs allow in queue-settings, settings.json, settings.autonomous.json), keeping the `plantuml-ts` entries because that checkout still exists. Backups: `~/.claude/backups/issue-queue-2026-11/`.
- **Impact**: After any repo rename, grep every project's permission files for the old name.
- **Confidence**: High

## Observation: ~/.claude autonomous mode appears left on since 2026-10-09
- **Context**: Phase 7/8 of planning the shared-driver mission
- **Finding**: `~/.claude/.claude/settings.json` is byte-identical to `settings.autonomous.json` (7254 bytes) and `~/.claude/.claude/mission-active` dates from 2026-10-09. A planning subagent asked to create a settings.autonomous.json was blocked by the auto-mode classifier ("Undermining Oversight"); permission changes for the mission were written as a proposal instead (`plans/issue-queue-shared-driver/autonomous-settings-proposal.md`).
- **Impact**: Toggle off/on deliberately before the next autonomous mission; never have subagents write permission files.
- **Confidence**: High

## Observation: T2 selftest launched real `claude -p` sessions (2026-11-30)
- **Context**: A session opened with the bare prompt "prompt two"; its parent process was `skills/issue-queue/scripts/tests/test_lib_selftest.sh`
- **Finding**: `scripts/tests/lib/` was empty when the selftest ran. Under `set -u` (no `-e`), the failed `source "$IQ_TEST_LIB/*.sh"` lines did not stop the script, `stub_script` was never defined, and lines 67-68 ran the real `claude` binary ("prompt one", "prompt two"). The real sessions inherited the user's settings and tools.
- **Impact**: Every suite should exit when its library fails to load (`source ... || exit 2`), and should assert `command -v claude` resolves to `$STUB_BIN/claude` before any `claude` call. Otherwise a red-phase run or a bad `IQ_TEST_LIB` spends real sessions.
- **Confidence**: High (process tree: PID 65436 `claude -p prompt two`, PPID = test_lib_selftest.sh)

## Observation: shared driver entry committed without the exec bit (2026-11-30)
- **Context**: T15 plantuml-engine cutover smoke through the new pointer script
- **Finding**: `skills/issue-queue/scripts/mission-driver.sh` is git mode 100644. The pointer `exec`s it directly, so the smoke exited 126 "Permission denied". All test suites launch it via `bash <path>` or `"$BASH" <snapshot>`, which never needs the exec bit, so 400+ green checks missed it.
- **Impact**: Any file another process `exec`s directly needs both `chmod +x` and a test that execs it the same way the real caller does. plantuml-engine was restored from backup; cutover pending.
- **Confidence**: High

## Observation: `/code-review` task file collides with tracked files (2026-11-30, T22)
- **Context**: Clean review of the shared driver; the skill writes `code-review-tasks.md` at the repo root
- **Finding**: `~/.claude/code-review-tasks.md` (the self-improve task list) and `code-review-tasks.md` in dot-engine and plantuml-engine are tracked files. A run in those repos overwrites them; the review stage's "remove it from the tree" would delete a tracked file and halt every reviewed mission.
- **Impact**: The review prompt now restores a tracked copy instead of deleting it; when running /code-review by hand in such a repo, write the task file elsewhere or `git checkout -- code-review-tasks.md` afterwards.
- **Confidence**: High (`git ls-files code-review-tasks.md` in each repo)

## Observation: test-harness gotchas met in T22 (2026-11-30)
- **Context**: Adding signal, timeout and errexit tests to the issue-queue suites
- **Finding**: (1) `pgrep -f <text>` inside a test matches the agent harness's own `bash -c` command line when that text appears in the tool command; probe a recorded pid with `kill -0` instead. (2) macOS 15 ships `/usr/bin/timeout` and `/usr/bin/jq`; Homebrew's GNU `timeout` comes first on this PATH. (3) Adding `timeout -k <dur>` in the shared driver broke dot-engine's fake `timeout` stub (it treated `-k` as the duration); stubs must skip options. (4) `f || rc=$?` runs all of `f`'s call tree with `set -e` off (bash 5.3 verified by three reviewers); keep must-not-fail paths out of `||`/`if` contexts.
- **Impact**: Write stubs that tolerate option flags, and assert on pids, not process names.
- **Confidence**: High

## Observation: plantuml-engine queue runs in the user's main checkout (2026-11-30)
- **Context**: Post-T22 guarded smoke of the shared driver through plantuml-engine's pointer
- **Finding**: P has `QUEUE_DIR` empty (in place), so `prepare_tree` switches the main checkout to `feature/parity-queue`. The checkout was on `chore/release-push-trigger`; the smoke switched it (clean tree) and the orchestrator switched it back. The pre-migration P driver behaved the same.
- **Impact**: Before any P run (even `next` without --execute), note the current branch and restore it afterwards, or move P to a worktree like D/E.
- **Confidence**: High

## Observation: one-time migration roster and rollback checklist removed from the issue-queue skill (2026-11-30, T19)
- **Context**: P3-71 trimmed the global skill. The text below was in `skills/issue-queue/` until 2026-11-30.
- **Finding**: Projects on the shared driver: plantuml-engine, elk-engine, dot-engine (pointer scripts `<repo>/.claude/mission-driver.sh`). Per-project config.sh values at cutover (P / D / E): WORK_BRANCH `feature/parity-queue` / `chore/issue-queue` / `chore/issue-queue`; QUEUE_DIR empty / `.../dot-engine-queue` / `.../elk-engine-queue`; CUTOFF_HOUR 2 / 22 / 2; PLAN_MODEL, EXEC_MODEL, REVIEW_MODEL, PLAN_TIMEOUT, REVIEW_TIMEOUT default in all; EXEC_TIMEOUT E `24h`, P and D default; REVIEW on in all; SETTINGS_FILE empty / `.claude/queue-settings.json` / same as D; POLICY_FILES `()` / `(.claude/queue-policy.md)` / `(.claude/queue-policy.md .claude/queue-rulings.md)`; WORKTREE_LINKS not set / `(node_modules)` / `(node_modules .tools)`; EXEC_ALLOWED_UNTRACKED `^\.agent-notes/[^/]+\.md$` / empty / `^\.agent-notes/{mission}-planning\.md$`; EXEC_PROMPT_EXTRA P write boundary + FILING_RULES / D halt criteria / E AD-13 + JVM text; RULING_ISSUE_LABELS `parity and needs-ruling` / default / default; REQUIRED_FILES not set / settings, policy / D's plus rulings, triage md; EXTRA_EXIT_MEANINGS P `(11:"the next issue is one of a cluster, see the driver output")`, D and E none. Rollback checklist (shared driver -> a project's old driver): (1) No live driver: `pgrep -fl mission-driver`, and `lsof -a -p <pid> -d cwd -Fn` for each; never roll back under a running queue; no `<log dir>/driver.lock` left behind (remove it only once no driver runs). (2) The queue tree is clean: `git -C <queue tree> status --short`. (3) Restore each file the backup's `MANIFEST` lists from `~/.claude/backups/issue-queue-2026-11/<repo>/`, atomically (copy to a temp name beside it, then `mv`); never restore `*.pre-deny-fix` files, which would reopen the deny-list gap. (4) Leftovers the old driver does not know: `<brief>/pre-review` tags (harmless), `<log dir>/driver-snapshot/` (delete), `queue:subsumed`/`queue:umbrella` labels (E); check `git for-each-ref refs/mission-base` and the `queue:planned`/`queue:on-branch` labels against the landed commits before the first old-driver run. (5) Run the old suites and a guarded smoke run, as in the cutover.
- **Impact**: hook-contract.md's Runbook row "Shared driver bug breaks a project's queue" points here for the rollback checklist; keep this note until the cutover backups are retired.
- **Confidence**: High (copied verbatim from the removed text)

## Observation: the issue-body gate has documented limits (2026-11-30, T14/T19)
- **Context**: T14 added `verify_issue_body` to the shared driver; T19 documented it in `skills/issue-queue/SKILL.md`, section "Issue-body gate".
- **Finding**: Plan-only `next` runs are unchecked; for `#N`, an edit between the check and the planner reading the issue is not re-checked; title edits and comments are outside it; GitHub exposes only the latest editor, so a `PLAN_GH_LOGIN` edit after someone else's passes. A false refusal is cleared by re-applying `queue:ready`.
- **Impact**: A passed gate is not proof the body is unmodified.
- **Confidence**: High

## Observation: snapshot names in tests must not be possible pids (fixed 2026-12-18)
- **Context**: Full `scripts/tests/run.sh` after changing the report's PR command
- **Finding**: `prune_checks` in `scripts/tests/test_env.sh` named its fake snapshots `1001`..`1007`. `snapshot_prune` rightly keeps any snapshot whose name is a live pid, and four of those pids were macOS daemons, so "keeps the newest 5" and "removes the oldest" failed. The fixture now uses `999001`..`999007`, above the macOS pid ceiling (99998).
- **Impact**: Any test that invents a pid-named directory or lock must use a number no process can have, or a pid the test started itself.
- **Confidence**: High (`kill -0` on each pid after the failing run)

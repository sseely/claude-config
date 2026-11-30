# config.sh reference

`<repo>/.claude/issue-queue-custom/config.sh` is sourced once at startup. Data
only: no commands with side effects. Precedence: env override, then config, then
default. Repo-relative paths resolve against `IQ_REPO_DIR`. Binding source:
`plans/issue-queue-shared-driver/decisions.md` (Contract: config.sh).
P = plantuml-engine, D = dot-engine, E = elk-engine.

## Variables

| Variable | Type | Default | Env override | P / D / E |
|---|---|---|---|---|
| `WORK_BRANCH` | string, required | none | `MISSION_BRANCH` | `feature/parity-queue` / `chore/issue-queue` / `chore/issue-queue` |
| `QUEUE_DIR` | abs path or empty (= in place) | empty | `MISSION_QUEUE_DIR` | empty / `.../dot-engine-queue` / `.../elk-engine-queue` |
| `CUTOFF_HOUR` | 0-23 | 2 | `MISSION_CUTOFF_HOUR` (`MISSION_CUTOFF_EPOCH` tests only) | 2 / 22 / 2 |
| `PLAN_MODEL` | alias | opus | `MISSION_PLAN_MODEL` | default in all |
| `EXEC_MODEL` | alias | fable | `MISSION_EXEC_MODEL` | default in all |
| `REVIEW_MODEL` | alias | `$EXEC_MODEL` | `MISSION_REVIEW_MODEL` | default in all |
| `PLAN_TIMEOUT` | timeout(1) duration | 2h | `MISSION_PLAN_TIMEOUT` | default in all |
| `EXEC_TIMEOUT` | timeout(1) duration | 12h | `MISSION_EXEC_TIMEOUT` | E sets `24h`; P, D default |
| `REVIEW_TIMEOUT` | timeout(1) duration | 4h | `MISSION_REVIEW_TIMEOUT` | default in all |
| `REVIEW` | on \| off | on | `MISSION_REVIEW` | on in all |
| `SETTINGS_FILE` | repo-relative, optional | empty (no `--settings`) | none | empty / `.claude/queue-settings.json` / same as D |
| `POLICY_FILES` | array, repo-relative | `()` (no policy flag) | none | `()` / `(.claude/queue-policy.md)` / `(.claude/queue-policy.md .claude/queue-rulings.md)` |
| `WORKTREE_LINKS` | array of repo-relative names | `()` | none | not set / `(node_modules)` / `(node_modules .tools)` |
| `EXEC_ALLOWED_UNTRACKED` | ERE on porcelain paths; `{mission}` becomes the brief name | empty (brief dir only) | none | `^\.agent-notes/[^/]+\.md$` / empty / `^\.agent-notes/{mission}-planning\.md$` |
| `EXEC_PROMPT_EXTRA` | string appended to the exec prompt | empty | none | P write boundary + FILING_RULES / D halt criteria / E AD-13 + JVM text |
| `RULING_ISSUE_LABELS` | string used in prompts | `needs-ruling` | none | `parity and needs-ruling` / default / default |
| `REQUIRED_FILES` | array, repo-relative | `()` | none | not set / settings, policy / D's plus rulings, triage md |
| `EXTRA_EXIT_MEANINGS` | array of `code:text` | `()` | none | `(11:"the next issue is one of a cluster, see the driver output")` / none / none |

`LOG_DIR` is `$MISSION_LOG_DIR` or `$IQ_REPO_DIR/.claude/mission-logs`
(unchanged location). Lock: `$LOG_DIR/driver.lock`. Report:
`$LOG_DIR/morning-report.md`.

### Label lag (env only, not config.sh)

GitHub's label-filtered issue listing can trail a label write. With source
`next`, the driver polls `queue:planned` after the two writes the next pass
depends on (`lib/labels.sh`):

| After | Waits until | On timeout |
|---|---|---|
| a planner `ready` | the listing holds the planned issue | exit 2, `… (label lag)` |
| the `queue:on-branch` relabel | the listing no longer holds the issue | warning; the LANDED guard skips it |

`MISSION_LABEL_WAIT_INTERVAL` (default 5 s) and `MISSION_LABEL_WAIT_TIMEOUT`
(default 120 s). A named source (`#N`) reads the issue directly and never polls.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | done / one issue finished |
| 2 | blocked (includes hook protocol violations) |
| 3 | no outcome line from a planning session |
| 4 | mission halted or failed verification (includes review halt) |
| 5 | plan usage limit |
| 6 | cutoff |
| 10 | brief waits for `--execute` |
| 11 | `pick-issue` said `hold` |
| 64 | usage (includes bash < 4, unknown mode word) |
| 78 | not on plan login |
| 143 | signal |

### EXTRA_EXIT_MEANINGS

The driver's `exit_meaning` function maps a code to the sentence printed at the
end of a run: a `case` over `0` and the named `EXIT_*` constants (blocked, no
outcome, halted, plan limit, cutoff, waiting, not plan login) with a fallback
`exited <code>`. Each `code:text` entry in `EXTRA_EXIT_MEANINGS` is checked
first, so it adds a sentence for a code (P uses it for 11) or overrides a
built-in one. Codes without an entry fall back to `exited <code>`.

## Review stage (D12)

On by default; `REVIEW=off` (or `MISSION_REVIEW=off`) disables it.

1. Runs in `execute_planned` after the exec session lands and `verify_landed`
   passes, before the `queue:on-branch` relabel. Skipped when `REVIEW=off`.
2. Tags `<brief>/pre-review` at the landed sha. The existing
   `<brief>/pre-squash` tag is untouched.
3. A fresh session (`REVIEW_MODEL`, `REVIEW_TIMEOUT`, same settings and policy)
   runs in the queue tree. Prompt: run `/code-review "commit range <base>..HEAD"`;
   fix every item in `code-review-tasks.md` (Critical, Warning, Suggestion,
   Note; Notes by adding the suggested comment). A finding disproved against
   the source is refuted and listed with file:line evidence. Re-run the brief's
   gates. Amend all fixes into the single mission commit (unsigned,
   `commit.gpgsign=false`). Copy `code-review-tasks.md` to
   `$LOG_DIR/<brief>-review-tasks.md`, then remove it from the tree (never
   committed). Print exactly one last line: `REVIEW: done <fixed> <refuted>` or
   `REVIEW: halted <reason>`. Halt only when a fix needs a maintainer ruling,
   contradicts a locked decision, or gates stay red after 2 attempts.
4. The driver re-runs `verify_landed` (one commit on base, clean tree).
   `halted`, timeout, missing line, or failed verify gives exit 4 through
   `halt_mission`, with a comment starting `Review stage:`.
5. Resume: on rerun, a planned issue whose `<brief>/pre-review` tag exists and
   whose mission commit is landed resumes at step 3 without re-running the exec
   session.
6. Exit 5/78 inside review behave as in exec.

The report adds per mission a line `Review: <fixed> fixed, <refuted> refuted`
and lists refuted findings under the open questions.

## Runbook (summary)

Full table in [hook-contract.md](hook-contract.md#runbook).

| Failure mode | Detection | Remedy |
|---|---|---|
| Shared bug | misbehaviour after cutover | restore the project's backup from `~/.claude/backups/issue-queue-2026-11/<repo>/` |
| Hook protocol violation | exit 2 `unexpected pick` | fix stdout grammar, `chmod +x` |
| Review loop | `REVIEW: halted` or timeout, exit 4 | resolve the item, or `REVIEW=off` |
| Hook session limit | hook exit 5 | driver passes 5 through; wait and relaunch |

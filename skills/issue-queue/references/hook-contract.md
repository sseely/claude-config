# Hook contract

Project hooks customise the shared driver
(`~/.claude/skills/issue-queue/scripts/mission-driver.sh`). Binding source:
`plans/issue-queue-shared-driver/decisions.md` (D4, Contract: hooks). P =
plantuml-engine, D = dot-engine, E = elk-engine.

## Hooks at a glance

| Hook | Called | Args | stdout | Exit |
|---|---|---|---|---|
| `before-planning` | source `next`, once per run, before the first `pick-issue` | none | to driver log | 0 continue; else driver exits with it (1 becomes 2) |
| `pick-issue` | source `next`, every planning pass, after `prepare_tree` | none | exactly one line: `next` \| `#<N>` \| `done` \| `hold <text>` | 0; anything else, or any other stdout, is exit 2 quoting it. `hold` is exit 11 with text in report. Absent = `next` |
| `mode-<word>` | source `<word>` (`^[a-z][a-z-]*$`, not `next`), after lock + cutoff | none | to driver log | becomes the driver's exit. Missing hook is 64 |
| `after-land` | after `queue:on-branch` relabel + comment, before `write_report` | `<issue-number> <short-sha>` | to driver log | ignored (logged with code) |
| `after-queue` | `next --execute` only, when the run ends by cutoff (before exit 6), planner `done`, or `pick-issue` `done`; never on 2/3/4/5/78. Lock held; driver writes report "running after-queue checks" first | none | each line appended to final status, joined `; ` | never changes the driver's exit. Must write only under `IQ_LOG_DIR`; dirty tree after it gives a warning in status |

## Rules common to every hook

- Location: `$IQ_CUSTOM_DIR/scripts/<name>`, i.e.
  `<repo>/.claude/issue-queue-custom/scripts/<name>`. Fixed names.
- Absent: default behaviour. Present but not executable: exit 2
  `hook <name> is not executable`.
- Called as a fresh process (not sourced). cwd = `IQ_QUEUE_DIR`. Hooks run live
  from the repo; only the driver code runs from the snapshot (D3).
- stderr goes to the driver output. stdout is protocol for `pick-issue` and
  `after-queue`, log text for the others.
- **Exit 5 or 78 pass-through:** from any hook, the driver exits with the same
  code (after `finish`). 5 = plan usage limit, 78 = not on plan login. Hooks
  that run a claude session get this for free by using `session.sh` and
  propagating its exit.
- `session-policy` is not a hook; use `POLICY_FILES` in `config.sh`.

## Exported environment (all hooks)

| Variable | Meaning |
|---|---|
| `IQ_REPO_DIR` | main repo checkout |
| `IQ_QUEUE_DIR` | queue tree (= repo when `QUEUE_DIR` is empty) |
| `IQ_CUSTOM_DIR` | `<repo>/.claude/issue-queue-custom` |
| `IQ_WORK_BRANCH` | queue work branch |
| `IQ_LOG_DIR` | log dir (`$MISSION_LOG_DIR` or `<repo>/.claude/mission-logs`) |
| `IQ_DRIVER_DIR` | snapshot dir the driver runs from |
| `IQ_SOURCE` | `next`, `#N`, or the mode word |
| `IQ_EXECUTE` | `0` or `1` |
| `IQ_CUTOFF_EPOCH` | cutoff as epoch seconds |
| `GH_TIMEOUT` | timeout applied to gh calls |
| `IQ_PASS` | `pick-issue` only: 1-based planning pass |

## Per-hook detail

### before-planning

- Call site: source `next`, once per run, before the first `pick-issue`.
- Inputs: environment only.
- stdout: free text, written to the driver log.
- Exit: 0 continues. Any other code ends the driver with that code, except
  1 which is reported as 2. 5/78 pass through. Example user: E triage.

### pick-issue

- Call site: source `next`, each planning pass, after `prepare_tree`.
- Inputs: environment including `IQ_PASS`.
- stdout grammar (exactly one line, nothing else):

```
line = "next" | "#" N | "done" | "hold " text
```

  - `next`: let the planner choose (same as hook absent).
  - `#<N>`: plan issue N.
  - `done`: queue finished; leads to `after-queue` on `--execute`.
  - `hold <text>`: driver exits 11; text goes into the report.
- Exit: 0 only. Non-zero (except 5/78), or any other stdout, is exit 2 with the
  offending output quoted (`unexpected pick`). Logs belong on stderr.
- Example users: P clusters, E umbrella-first.

### mode-<word>

- Call site: extra source word when `scripts/mode-<word>` exists, after lock and
  cutoff checks. `<word>` matches `^[a-z][a-z-]*$` and is not `next`.
- stdout: driver log. Exit: becomes the driver's exit. Missing hook: 64.
  Example: E `triage`.

### after-land

- Call site: `execute_planned`, after the `queue:on-branch` relabel and comment,
  before `write_report`.
- Args: `<issue-number> <short-sha>`. stdout: driver log.
- Exit: ignored, logged with its code. 5/78 still pass through. Example: E
  `land_members`.

### after-queue

- Call site: `next --execute` only, when the run ends by cutoff (before exit 6),
  planner `done`, or `pick-issue` `done`. Never on exit 2/3/4/5/78.
- The lock is held. The driver writes the report "running after-queue checks"
  first. Hooks may run for hours (D overnight survey, up to 22h).
- stdout: each line is appended to the final status, joined with `; `.
- Exit: never changes the driver's exit. Write only under `IQ_LOG_DIR`; a dirty
  tree afterwards adds a warning to the status. Example: D survey/gate/bytediff.

## session.sh helper

For hooks that start a claude session:

```
"$IQ_DRIVER_DIR/session.sh" <log> <model> <timeout> <prompt>
```

Applies `SETTINGS_FILE`, joined `POLICY_FILES`, and the plan-login check.
Prints the final result text on stdout.

| Exit | Meaning |
|---|---|
| 0 | ok |
| 5 | plan usage limit |
| 78 | not on plan login |
| 124 | timeout |
| other | claude's own exit code |

A hook should return 5/78 unchanged so the driver passes them through.

## Gotchas

- The driver calls `pick-issue` and similar inside `$(...)`; it re-raises 5/78
  with `|| exit $?`. A hook that swallows those codes hides a plan limit.
- Hook stdout is protocol; send diagnostics to stderr.
- `after-queue` must leave the queue tree clean.

## Runbook

| Failure mode | Detection | Remedy |
|---|---|---|
| Shared driver bug breaks a project's queue | Driver output or smoke run misbehaves after cutover; `git -C ~/.claude log` shows the change | Stop the driver (never kill a live one mid-mission without the user), restore the project's backup files from `~/.claude/backups/issue-queue-2026-11/<repo>/` (atomic swap: write temp, then `mv`), rerun smoke |
| Hook protocol violation | Exit 2 with `unexpected pick` quoting the stdout, or `hook <name> is not executable` | Make `pick-issue` print exactly one grammar line and diagnostics to stderr; `chmod +x` the hook |
| Review loop never converges | Issue comment starting `Review stage:`, log shows `REVIEW: halted <reason>`, or the review session timed out (`REVIEW_TIMEOUT`); driver exit 4 | Read `$LOG_DIR/<brief>-review-tasks.md`, resolve the halted item. To bypass: `REVIEW=off` in `config.sh` or `MISSION_REVIEW=off` for one run. A rerun resumes at review if the `<brief>/pre-review` tag exists |
| Hook session hits plan limit | Hook exits 5 (or 78 when not on plan login); driver exits the same after `finish` | Wait for the usage window to reset (5) or log in with the plan account (78), then relaunch; nothing to repair |

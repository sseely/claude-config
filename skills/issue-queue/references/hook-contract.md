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
| `mode-<word>` | source `<word>` (`^[a-z][a-z-]*$`, not `next`), after lock, queue worktree, plan-login check and cutoff | none | to driver log | becomes the driver's exit. Missing hook is 64 |
| `after-land` | after `queue:on-branch` relabel + comment, before `write_report` | `<issue-number> <short-sha>` | to driver log | ignored (logged with code), except 5/78 (D4) |
| `after-queue` | `next --execute` only, when the run ends by cutoff (before exit 6), planner `done`, or `pick-issue` `done`; never on 2/3/4/5/78. Lock held; driver writes report "running after-queue checks" first | none | each line appended to final status, joined `; ` | never changes the driver's exit, except 5/78 (D4). Must write only under `IQ_LOG_DIR`; dirty tree after it gives a warning in status |

## Rules common to every hook

- Location: `$IQ_CUSTOM_DIR/scripts/<name>`, i.e.
  `<repo>/.claude/issue-queue-custom/scripts/<name>`. Fixed names.
- Absent: default behaviour. Present but not executable: exit 2
  `hook <name> is not executable`.
- Called as a fresh process (not sourced). cwd = `IQ_QUEUE_DIR`, stdin
  `/dev/null`. Hooks run live from the repo; only the driver code runs from the
  snapshot (D3).
- stderr goes to the driver output as it is written. stdout is captured: it is
  protocol for `pick-issue` and `after-queue`, and log text for the others,
  which reaches the driver output only when the hook exits (use stderr for
  progress in a long hook). A hook must not leave a background process holding
  its stdout, or the driver waits for it.
- No driver-side timeout: `after-queue` legitimately runs for many hours (D's
  survey). A hook bounds its own external calls (`timeout "$GH_TIMEOUT" gh …`,
  `MISSION_SURVEY_TIMEOUT`).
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
| `IQ_PASS` | `pick-issue` only: 1-based planning pass (execution passes are not counted) |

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
  offending output quoted (`blocked: pick-issue exited N: …`, `pick-issue said
  '…'`, `pick-issue printed more than one line: …`). Logs belong on stderr.
- Example users: P clusters, E umbrella-first.

### mode-<word>

- Call site: extra source word when `scripts/mode-<word>` exists, after the
  lock, the queue worktree (created if missing), the plan-login check (78) and
  the cutoff check. `<word>` matches `^[a-z][a-z-]*$` and is not `next`.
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
- Exit: never changes the driver's exit, except 5/78, which pass through as from
  any hook (D4). Write only under `IQ_LOG_DIR`; a dirty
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
| 64 | usage (wrong argument count, bash < 4) |
| 2 | `lib/session.sh` or `config.sh` could not be loaded (says which on stderr) |
| other | claude's own exit code |

A hook should return 5/78 unchanged so the driver passes them through.

## Gotchas

- The driver's `run_hook` captures a hook's stdout and, when the hook exits 5
  or 78, logs it and exits with that code itself; no caller handles it. A hook
  that swallows those codes (e.g. `session.sh … || true`) hides a plan limit.
- Hook stdout is protocol; send diagnostics to stderr.
- `after-queue` must leave the queue tree clean.

## Runbook

| Failure mode | Detection | Remedy |
|---|---|---|
| Shared driver bug breaks a project's queue | Driver output or smoke run misbehaves after cutover; `git -C ~/.claude log` shows the change; the report's `**Driver:**` line names the sha (`-dirty` = uncommitted edits ran) | Roll back with the checklist below |
| Hook protocol violation | Exit 2 with `pick-issue said '…'`, `pick-issue printed more than one line: …` or `pick-issue exited N: …` quoting the stdout, or `hook <name> is not executable` | Make `pick-issue` print exactly one grammar line and diagnostics to stderr; `chmod +x` the hook |
| Label lag or gh outage | Exit 2 `… (label lag)`, `… (gh issue list failed during the wait)`, `could not list the queue:planned issues`, or `#N has a brief … but queue:planned does not list it` | Check `gh issue list --label queue:planned`; rerun once gh answers. Nothing to repair |
| Landed but the relabel failed | Exit 4, halt comment `landed as <sha>, but relabelling queue:planned -> queue:on-branch failed` | `gh issue edit <N> --remove-label queue:planned --add-label queue:on-branch`, then `git update-ref -d refs/mission-base/<N>`; the commit is already on the branch |
| Stale lock | Exit 2 `another driver is running as pid <P>` with no such driver (`pgrep -fl mission-driver`), or a lock under a minute old with no pid | A dead holder's lock is replaced automatically (`replacing a stale lock …`); a reused pid needs `rm -r <log dir>/driver.lock` by hand once no driver runs |
| Missing tool or bad config | Exit 2 `<tool> is not on PATH`, or 64 with the variable named (`REVIEW must be on or off`, `… must be a timeout(1) duration`) | Install the tool (`timeout`: `brew install coreutils`) or fix `config.sh` |
| An unexpected command failure | `[mission-driver] error: '<command>' failed with exit N at <file>:<line>` on stderr, report status `exited N` | Read the named command; rerun once the cause is fixed |
| Review loop never converges | Issue comment starting `Review stage:`, log shows `REVIEW: halted <reason>`, or the review session timed out (`REVIEW_TIMEOUT`); driver exit 4 | Read `$LOG_DIR/<brief>-review-tasks.md`, resolve the halted item. To bypass: `REVIEW=off` in `config.sh` or `MISSION_REVIEW=off` for one run. A rerun resumes at review if the `<brief>/pre-review` tag exists |
| Hook session hits plan limit | Hook exits 5 (or 78 when not on plan login); driver exits the same after `finish` | Wait for the usage window to reset (5) or log in with the plan account (78), then relaunch; nothing to repair |

### Stopping a run

`kill <driver pid>` (TERM) stops it: the driver stops the running claude session
too, removes the lock, writes the report (`exited 143: stopped by a signal`) and
exits 143. A mission stopped mid-session leaves its `refs/mission-base/<N>`; the
next run resumes or halts on it (see the leftovers below). While a hook runs,
the driver acts on the TERM only once the hook returns (its stdout is being
captured): stop a long hook's own child first (D: the `timeout … npx tsx`
step).

### Rollback checklist (shared driver -> a project's old driver)

1. No live driver: `pgrep -fl mission-driver`, and `lsof -a -p <pid> -d cwd -Fn`
   for each; never roll back under a running queue. No `<log dir>/driver.lock`
   left behind (remove it only once no driver runs).
2. The queue tree is clean: `git -C <queue tree> status --short`.
3. Restore each file the backup's `MANIFEST` lists from
   `~/.claude/backups/issue-queue-2026-11/<repo>/`, atomically (copy to a temp
   name beside it, then `mv`); never restore `*.pre-deny-fix` files, which would
   reopen the deny-list gap.
4. Leftovers the old driver does not know: `<brief>/pre-review` tags (harmless),
   `<log dir>/driver-snapshot/` (delete), `queue:subsumed`/`queue:umbrella`
   labels (E). Check `git for-each-ref refs/mission-base` and the
   `queue:planned`/`queue:on-branch` labels against the landed commits before
   the first old-driver run.
5. Run the old suites and a guarded smoke run, as in the cutover.

### Upgrading the shared driver

The snapshot (D3) protects a running queue from driver edits, but hooks,
`config.sh` and `report.mjs` are read live and carry no contract version. Change
the shared driver only when no project driver is running, and change a hook
contract together with every project's hooks in the same step.

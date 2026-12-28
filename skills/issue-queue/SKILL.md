---
name: issue-queue
description: >
  Run and supervise the current project's GitHub issue queue from this
  session. Launches the project's mission driver in the background (fresh
  claude -p sessions plan and execute queue:ready issues), verifies what
  landed, and reports what needs the maintainer. Project specifics live in
  .claude/issue-queue-custom/README.md. Use on "resume the queue", "run the
  queue", "work the issues", or to check on a queue run.
---

# Issue queue

A mission driver takes the repository's GitHub issues labelled `queue:ready`,
plans each with `/plan-mission --unattended #N`, and executes the brief, one
fresh `claude -p` session per step. A review session then fixes what
`/code-review` finds. Each mission lands as one unsigned commit with
`Refs: #N`. This session checks the state, launches the driver, waits,
verifies what landed, and reports. The maintainer signs, pushes and merges.

## How it is built

- **Shared driver:** one driver, `~/.claude/skills/issue-queue/scripts/mission-driver.sh`
  (with `lib/*.sh`, `session.sh`, `mission-report.mjs`, and a core test suite
  under `scripts/tests/`), serves every project. At startup it snapshots
  `scripts/` to `$LOG_DIR/driver-snapshot/<pid>/` and re-execs the copy, so
  edits or branch switches in `~/.claude` cannot reach a running queue.
- **Per-project pointer script:** `<repo>/.claude/mission-driver.sh` keeps its
  name, sets `MISSION_REPO_DIR` to its repository and `exec`s the shared
  driver. Launch commands and `pgrep mission-driver` work as before.
- **`config.sh`:** `<repo>/.claude/issue-queue-custom/config.sh` holds the
  project's settings (queue checkout, branch, labels, cutoff, models, review
  switch). Reference: [references/config.md](references/config.md).
- **Hooks:** executable scripts in `<repo>/.claude/issue-queue-custom/scripts/`
  (`before-planning`, `pick-issue`, `mode-<word>`, `after-land`,
  `after-queue`) carry project behaviour; absent hooks are skipped. They run
  live, not from the snapshot, so change the shared driver only when no queue
  runs, and change a hook contract together with every project's hooks.
  Contract, runbook, rollback and stop procedure:
  [references/hook-contract.md](references/hook-contract.md).
- **Project report and tests:** an optional `report.mjs` extends the morning
  report (its `rulingsExcludeLabels: string[]` export keeps issues with those labels out of
  "Rulings waiting on you"); project tests live beside the hooks.

## Project settings

1. Find the repository: `git rev-parse --show-toplevel` and
   `gh repo view --json nameWithOwner`. The issues are that repository's.
2. Read `<repo>/.claude/issue-queue-custom/README.md` in full before anything
   else. If it is missing, stop and say the project has no queue set up.
3. The README names the driver, the checkout or worktree and branch the queue
   runs in, the cutoff, the launch commands, and the project's own checks,
   exit codes, verification, report items, labels and limits. Where it differs
   from this file, the README wins.
4. Project scripts live in `.claude/issue-queue-custom/scripts/` when the
   README mentions them.

"Resume the queue" means: check the state and start the queue without asking
again, unless the README says the queue is held. Any other instruction in the
same message takes precedence.

## Before launching

1. **Drivers already running:** `pgrep -fl mission-driver`, then for each pid
   `lsof -a -p <pid> -d cwd -Fn`. A driver whose working directory is in this
   repository or its queue worktree is ours: wait for it, never start a second.
   Others share CPU and the plan's usage limit; say so. The README names any
   queue that must not run at the same time.
2. **Load:** `uptime`. Above the README's load threshold (default 12), say so
   and ask before launching.
   Timing-capped gates and surveys fake timeouts under load.
3. **Tree:** `git status -sb` in the queue checkout must be clean. Do not clean
   it without asking.
4. **Leftovers:** `git for-each-ref refs/mission-base`. An entry means a
   mission halted or died part way; read its issue. A planner blocked
   unattended leaves no brief, only `.plan-mission-progress.md`: see the
   [Brief contract](../plan-mission/references/brief-structure.md#brief-contract).
5. **What will run:** `gh issue list --label queue:ready`, `--label
   queue:planned` and `--label needs-ruling`. An issue with "Blocked by #N"
   waits until #N is closed or `queue:on-branch`. Rulings don't block the
   queue, but tell the maintainer about them.
6. **Project checks:** run the README's.

## Common causes

The queue works on causes, not only issues. When three or more open issues
share a mechanism (the same upstream class, source file or construct), propose
one combined ticket to the maintainer before the queue plans them one by one.
The README names the project's mechanism (tool, ticket label, body format).
Open or relabel tickets only on the maintainer's word.

A combined ticket is an Epic whose members are its sub-issues:
`gh issue create --type Epic`, then `gh issue edit <member> --parent <ticket>`.
An issue has one parent; if a member already has another, ask before moving it.

## Epics

Labels decide what runs; a type or a parent never does. Before launching, read
the epics that are queued:
`gh issue list --label queue:ready --type Epic --json number,title,subIssues`.

- **An epic and its own sub-issue both `queue:ready`:** the same work could be
  planned twice. Tell the maintainer, unless a "Blocked by" line or the README
  settles the order.
- **An epic that only groups work** (its sub-issues are separate missions):
  never propose it for `queue:ready`; propose the sub-issues. If one is queued,
  say so before launching.
- **An epic that landed:** the driver relabels only the epic. The report's
  "Landed epics with open sub-issues" lists the rest; a mission may resolve only
  some, so check each against the diff and the brief before proposing to close
  or requeue it.

## Launching

Run the driver as a background Bash command (`run_in_background: true`) from
the directory the README gives. Never run it in the foreground, never with
`&`, and never under `/loop`. The usual forms:

```sh
<driver> next --execute     # work the queue until done, halt, limit or cutoff
<driver> '#N' --execute     # one named issue
<driver> next               # plan only: exit 0 once a brief is written, 10 if one already waits
```

The driver runs on the claude.ai plan login only, never API billing.

**Cutoff:** no mission starts after the project's next `CUTOFF_HOUR`. A queue
launched on a Saturday instead runs until 02:00 on Monday, in every project
and whatever the README says. The driver sets this at launch and logs it as
`no mission starts after …`; give the maintainer that time when you launch.

Don't poll while it runs; the harness wakes this session when the driver exits.
`pgrep mission-driver` still finds a running queue: the pointer script and the
shared driver keep that name.
If the maintainer asks for progress, read the last lines of the driver's output
file, then `$LOG_DIR/morning-report.md`, then the last `assistant`
text in the newest `$LOG_DIR/*-exec.jsonl` (via `jq`).

## When it exits

Read the morning report and the driver output. The README may add rows or
change a row's meaning.

| Exit | Meaning | What to do |
|---|---|---|
| 0 | queue done, one issue finished, or (without `--execute`) a brief just written | verify, then report; ask whether to execute a new brief |
| 2 | blocked: dirty tree, another driver, a parked named issue, label lag or gh failing (`… (label lag)`), a non-executable hook or pick-issue protocol error, a missing tool or REQUIRED_FILES entry | show the reason; don't clean the tree without asking |
| 2 | planner said blocked | read the plan log's `PLAN-MISSION` line; report it |
| 2 | issue-body gate refused a named `#N` (see "Issue-body gate"): the driver log says `refused #N: …` and the issue holds a comment starting `queue: body edited after queue:ready` or `queue: queue:ready not applied by <login>`, now labelled `needs-ruling` | tell the maintainer; once they have reviewed the body, they re-apply `queue:ready`; never relabel it yourself |
| 3 | planner gave no outcome line | read the plan log's last result; report |
| 4 | a mission halted or failed verification, including a review halt | read the issue's halt comment (`Review stage: ...` for a review halt) and the exec or review log's last result; state the cause in one or two sentences; don't relaunch without the maintainer |
| 5 | plan usage limit | say when to rerun |
| 6 | cutoff reached (the harness may call this "failed") | normal stop; a written brief waits for the next run |
| 10 | a brief was already waiting for `--execute` | ask whether to execute |
| 11 | `pick-issue` said `hold` | report the hold text (report status and driver output) |
| 64 | usage error, bad config value, bash < 4 | fix the command line or `config.sh` |
| 78 | not on the plan login | stop; the maintainer fixes auth |
| 143 | the driver was stopped by a signal | say so; a mission stopped mid-session resumes or halts on the next run |

## Issue-body gate

The issue body becomes the planner's feature description, so the driver checks
it first (`verify_issue_body` in `scripts/lib/plan.sh`; D6). It passes only
when the newest `queue:ready` label event was made by `PLAN_GH_LOGIN` (the plan
login) and no other login edited the body after it. Any gh or GraphQL failure,
missing field or unparseable timestamp refuses (fails closed).

- **Where it runs:** a picked `#N`, in `plan_once`, before any planner session;
  for source `next`, the planner's own pick, in `handle_ready`, before
  execution.
- **On refusal:** the log gets `refused #N: …`, the issue gets a comment
  starting `queue: body edited after queue:ready` or `queue: queue:ready not
  applied by <login>`, and the label moves to `needs-ruling` (from
  `queue:ready` for `#N`, from `queue:planned` for `next`). A named source
  exits 2; source `next` carries on with the next issue.
- **False refusal:** the maintainer re-applies `queue:ready` after reviewing
  the body.
- **Limits:**
  - A plan-only `next` run (no `--execute`) exits before the check.
  - For `#N`, an edit made between the check and the planner reading the issue
    is not re-checked.
  - Title edits and comments are outside the gate.
  - GitHub exposes only the latest editor, so an edit by `PLAN_GH_LOGIN` made
    after someone else's edit passes.

## Verify before reporting

A mission's claims are not evidence. For each new commit:

- The mission is exactly one commit, and its diffstat fits what the message
  says.
- Read `permission_denials` in the last `result` event of each exec log.
- Read every `needs-ruling` issue the mission filed and check its evidence
  yourself.
- Check that new issues follow the filing rules: searched before filing, one
  issue per mechanism, a "Blocked by" line where one applies, a type, and a
  parent when an open epic covers it.
- Run the README's extra verification.

### Review stage

Every mission gets a review stage after it lands and verifies (on by
default; a project sets `REVIEW=off` in `config.sh` to disable it). A fresh
`claude -p` session runs `/code-review` on the mission's commit range and
fixes every finding. Verify it too:

- **Tags:** the mission has two tags, `<mission>/pre-squash` (before the
  execution session squashed to one commit) and `<mission>/pre-review` (the
  landed commit before the first review; a resumed review keeps it).
  `git diff <mission>/pre-review HEAD` (or the landed sha) is exactly what the
  review stage changed.
- **Read the review diff.** Check that each fix is correct and within the
  write-set; the review session's claims are not evidence.
- **Review line in the report:** the morning report shows
  `Review: <fixed> fixed, <refuted> refuted` for each mission. The details
  are in `$LOG_DIR/<mission>-review-tasks.md`, which ends with the session's
  `REVIEW: done <f> <r>` or `REVIEW: halted <reason>` line. Spot-check every
  refuted finding: the session must give file:line evidence.
- A review halt, timeout or failed re-verification exits 4 and comments
  `Review stage: ...` on the issue; the mission stays unlanded.

## Report

Lead with what landed and what needs the maintainer. Always list, from the
morning report and `gh issue list --label needs-ruling`:

- every ruling waiting, one line each: the issue, the question, the options
  found. Rulings may be appended to the issue body as the maintainer's notes,
  so read the body as well as the comments;
- combined tickets waiting for approval, with the members each subsumes;
- sub-issues a landed epic left open, and which of them the mission resolved;
- conformance lost (expect zero), tests that lost lines, new accepted
  divergences;
- writes outside a mission's write-set, new dependencies, edits to locked
  decisions;
- unreviewed auto-confirmed decisions;
- the open-issue count, the number filed since the last run, and how many
  went to an existing ticket instead;
- the README's extra report items.

## Never

- Sign, push, rebase or open a PR. Signing is the maintainer's; the README
  says what this session prepares for the hand-over.
- Relaunch after exit 4, or relabel issues on your own initiative, except to
  apply a ruling the maintainer gave or to put an issue they named into
  `queue:ready`.
- Edit tracked files in the queue checkout while the driver runs.
- Write outside this repository, apart from `/tmp`, tool caches and this
  session's memory. Never `~/.claude`; the README lists sibling repositories
  that are off limits.
- Replace a driver script in place while a run could be in progress: Bash
  reads a script incrementally, so replace it atomically (write, then `mv`).

## Labels

`queue:ready` (the planner may pick it), `queue:planned` (brief written,
mission pending), `queue:on-branch` (landed on the queue branch; closes when
the branch merges), `needs-ruling` (waits on the maintainer; the queue skips
it), `follow-up` (found by a mission; not queued until the maintainer says
so). The README lists the project's other labels.

# Autonomous Execution Protocol — reference

Lookup material for `rules/autonomous-execution.md`. The binding trigger —
these rules apply only when a mission brief is active — lives in that rule
file and is always resident. This is the full protocol: brief structure,
startup/compaction sequence, batch execution, quality gates, decision rules,
commit discipline, progress tracking, and session end.

## Detecting Autonomous Mode

A session is autonomous when a **mission brief** is active. The
brief is a directory (e.g., `plans/my-feature/`) referenced in
the initial prompt. If no brief is referenced, these rules do
not apply.

## Brief structure

The brief is a directory, not a single file:

```
plans/[feature]/
  README.md            ← index + status (read this first)
  decisions.md         ← architecture decisions
  batch-N/overview.md  ← batch description + task table
  batch-N/TN-name.md   ← individual task spec (usable as
                         agent prompt directly)
  diagrams/*.md        ← PlantUML diagrams (see rules/diagrams.md)
  decision-journal.md  ← appended during execution
```

The executor only needs to read **README.md** to orient. It
reads batch and task files on demand as it reaches them. Do not
load the entire plan directory into context at once.

## Startup Sequence

1. Read `README.md` from the brief directory
2. Read `decision-journal.md` (may have entries from earlier
   in the session, before compaction)
3. Identify which batch to start based on `[x]`/`[ ]` markers
   in README.md
4. Read that batch's `overview.md`
5. Announce: "Starting Batch N. Tasks: T1, T2, ..."
6. If the README's `## GitHub issues` section says `Progress comments:
   executor`, comment on each deliverable issue this batch starts
7. Begin work

## After Every Compaction

Same as the Startup Sequence above, but re-read every file from disk —
do not trust the compacted summary. This is non-negotiable: the brief on
disk is the source of truth.

## Executing a Batch

1. Read the batch's `overview.md` to identify all tasks
2. Verify no write-set conflicts between parallel tasks
3. For each task, read its `TN-name.md` file — this contains
   the full agent prompt (context, write-set, read-set,
   contracts, quality bar). Pass it directly to the agent.
4. Launch parallel agents per `parallelism.md` rules
5. Wait for all agents to complete
6. Run quality gates (see below)
7. If gates pass: mark tasks `[x]` in both the batch
   `overview.md` and the brief's `README.md`, commit. For each deliverable
   issue whose last task this batch finished, post the finished comment
8. If gates fail: fix issues, re-run gates, then proceed
9. Compact before moving to the next batch: `/compact preserve
   decision journal, current batch number, and any unresolved
   issues. Completed batches are recorded in the mission brief
   on disk — drop their details from context.`
10. Move to next batch

## Quality Gates (mandatory between batches)

After completing every batch, run all commands listed in the
mission brief's "Quality Gates" section. Additionally:

- Verify no files were modified outside the declared write-set
  (compare `git diff --name-only` against the batch's file list)
- Verify each completed task has exactly one commit, plus any fix
  commits a quality gate required
- Log gate results in the decision journal

If a quality gate fails:
1. Attempt to fix (max 2 tries per gate)
2. If fix succeeds, re-run all gates from scratch
3. If the second fix fails, stop *changing code* — the attempt budget
   is spent. Investigation is not: continue diagnosing until you can
   state the mechanism, then STOP and log it.

See `rules/diagnosis.md` for the diagnosis artifact that governs this cap.

This 2-fix cap bounds attempts to fix *one specific failing gate check*.
It is a distinct counter from the consecutive-fix stop rule below, which
bounds repeated edits to *one code location/approach* across the whole
task — the two rules govern different objects and are tracked separately.

### Quality Gate format (for mission briefs)

Each gate entry in the brief must define:

```
- command: <exact bash command>
  pass: <what exit code / output constitutes success>
  on_fail: retry | fix_and_rerun | stop
```

Example:
```
Quality Gates:
- command: npm test
  pass: exit 0
  on_fail: fix_and_rerun
- command: npm run lint
  pass: exit 0
  on_fail: fix_and_rerun
- command: git diff --name-only HEAD~1
  pass: output matches declared write-set only
  on_fail: stop
```

## Decision-Making Rules

### STOP and wait for human input when:

- Any stop condition listed in the mission brief is triggered
- A task requires modifying files outside its declared write-set
  AND those files aren't in any other task's write-set either
- Two consecutive quality gate failures on the same check
- The implementation contradicts an architecture decision in the
  brief
- An external service (API, database, third-party) behaves
  unexpectedly
- You realize a task was mis-scoped and actually needs to be
  split into subtasks

### PUSH FORWARD with judgment when:

- Any push-forward condition listed in the mission brief applies
- The choice is purely stylistic and doesn't affect behavior
- A task is simpler than estimated and can be done in fewer steps
  *(log a decision-journal entry explaining why before proceeding)*
- An error message is self-explanatory and the fix is obvious
- A dependency needs a minor/patch version bump

### Consecutive-fix stop rule

If the same code location or approach has been changed 3 or more times
consecutively without resolving the same failing check, **stop**. Three
consecutive failures signal an architectural or design problem that cannot be
resolved by iterating on the same approach. Document the failure in the
decision journal with the full error output and wait for human input.

### Always log the decision either way

Every non-trivial judgment call gets a row in the decision journal.
"Non-trivial" means: if a reasonable developer might have chosen
differently, log it.

## Commit Discipline

- Commit message format: see `~/.claude/rules/commits.md`. The conventions
  below are the autonomous-specific additions to that spec.
- One commit per task, plus fix commits where a quality gate requires
  them (not per file, not per batch)
- Commit message references the task ID: `feat(T3): add confirm
  endpoint`
- When the task has a deliverable issue, add the footer `Refs: #N`. The pull
  request body carries `Closes #N`
- Do NOT commit work-in-progress. If a task isn't done, don't
  commit it.
- If a quality gate fix requires changes to an already-committed
  task, create a `fix` commit referencing the task:
  `fix(T3): resolve lint errors in confirm endpoint`
- Mission-brief branches use merge commits when merging to main — see
  `rules/pr-workflow.md`'s Merge strategy section for the rule (single
  source of truth; squash destroys per-task commit IDs referenced
  throughout the decision journal and brief).

## Progress Tracking

- Update task checkboxes in the mission brief file on disk as
  tasks complete
- Track progress in the mission brief's checkboxes; use TodoWrite only if the
  session exposes it
- The mission brief's checkbox state is the canonical progress
  record, and the only one used to resume
- GitHub issues show progress to people, one per deliverable. Comment only when
  the README says `Progress comments: executor`: with `driver`, the issue queue
  comments and relabels; with `none` or no such line, there is nothing to post.
  What to post, and what to do when `gh` fails:
  `~/.claude/docs/reference/issue-tracking.md`
- Log each comment in the decision journal, so that a restart after compaction
  does not post it twice

## Session End

When all tasks are complete (or a stop condition is hit):
1. Run final quality gates on the full feature branch
2. Write a summary at the bottom of the mission brief:
   - Tasks completed vs planned
   - Decisions made (count, with any flagged for review)
   - Quality gate results
   - Any known issues or follow-ups
3. Append a one-line stop summary to the final commit's body — `plans/`
   is gitignored, so the commit is the only durable record of why a
   mission stopped or completed.
4. With `Progress comments: executor`, comment on each deliverable issue that is
   unfinished with the stop reason and what is needed to continue. List any
   comment that could not be posted in the summary
5. The notify-on-stop hook will chime

# Phase 0 — Recall prior findings

Full Phase 0 steps 0-6. The resume stub lives inline in `SKILL.md` (a resume
must not sit behind a hop).

---

Before doing any new work, check what's already known:

0. **Archive prior notes (fresh run only).** If
   `~/.claude/.self-improve-progress.md` does not exist, this is a fresh run:
   rename every undated `.agent-notes/self-improve-phase*.md` to
   `self-improve-<its run-start date>-phase*.md` (YYYY-MM-DD; use the
   earliest mtime in the set if the date is not recorded) before launching
   any agent. Agent G's and Agent I's launch conditions only check that a
   note exists, so a leftover undated note would fire them with stale
   content. On a resume the progress file exists and the undated notes are
   this run's own, so do not rename them.
1. Read `.agent-notes/` in the current working directory for
   any session observations from prior runs of this skill.
2. State what was found and how it affects scope. If a prior
   self-improve run produced findings that are already in
   `code-review-tasks.md`, skip re-deriving them.
3. Ensure the clone workspace exists:
   ```bash
   mkdir -p ~/temp/self-improve
   ```
   Any git repos cloned during research go here so local tools
   (grep, find, Glob) can run against them without network
   round-trips.
4. **Read the URL registry**: Load
   `~/.claude/skills/self-improve/research-urls.md`. This file is the
   single source of truth for which URLs Agents A, B, and C fetch. Check
   for any entries with `status: unreachable` or `status: deprecated` —
   flag these at the top of Phase 4 output as existing known gaps, not
   new findings.
5. **Prior-change regression gate**: If `code-review-tasks.md` exists with
   checked-off (`[x]`) items from a prior run, verify those changes landed
   cleanly:
   ```bash
   git log --oneline --since="180 days ago" -- ~/.claude/ | head -30
   ```
   For each commit that appears to implement a self-improve finding, read its
   diff (`git show <sha> --stat`) and confirm: (a) the change is still present
   in the config, (b) the area it touched has no new contradictions apparent
   from a quick grep. State the result explicitly — "Prior run implemented N
   changes; spot-checked M: [result]." If the prior run produced findings but
   zero commits followed, name that gap — it is itself a signal worth surfacing
   in Phase 4.
6. **Reconcile the task file against git, then rewrite it.** Checkbox state
   drifts: the 2026-07-24 task file was fully implemented across ~25 commits
   yet left every box unticked, which forced the next run to reconstruct
   state from history and risk re-deriving findings already fixed.

   For each unticked `[ ]` item in `code-review-tasks.md`, look for evidence
   it landed — a commit touching the named file, or the current file
   contents themselves. Tick the ones that are done and **write the file
   back** before any new analysis. Reconciling in your head does not help
   the next run; the file on disk is the handoff.

   **A missing commit is not proof of non-implementation.** When the target
   is gitignored — check `.gitignore` for the current list (e.g. `.mcp.json`,
   `.claude/`, and any Anthropic-proprietary `skills/doc-*` entries it
   matches) — a task can be genuinely complete with no commit to find.
   Check the file on disk before concluding anything, and record how each
   item was verified.

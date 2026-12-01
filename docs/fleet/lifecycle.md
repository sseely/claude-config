# Fleet Lifecycle — Retiring an Agent, Skill, or Hook

Today, retiring `agents/*.md`, `skills/*/SKILL.md`, or `hooks/*.py` is an ad
hoc `rm` with no check for references from `CLAUDE.md`, `rules/`, other
skills, or `settings.json`. This document is the procedure that replaces
"just delete it" — a search step, a confirm step, and a verify step, backed
by `scripts/check-references.py`. It adds no new machinery beyond that
script: no hook, no gate, no CI job.

## Procedure

1. **Search.** Before deleting a file, search for references to it by both
   forms it can appear in:
   - **By filename** — grep the repo for the literal path
     (`agents/<subdir>/<name>.md`, `skills/<name>/SKILL.md`,
     `hooks/<name>.py`) and for the bare filename on its own.
   - **By `name:` value** — an agent is invoked by its frontmatter `name:`
     field via `subagent_type`, not by its filename. Grep for
     `subagent_type: "<name>"` (and the unquoted/`=` form) separately from
     the filename search; the two rarely match by accident but the field is
     the one that actually breaks the Agent tool if it goes dangling.
   - Run `python3 scripts/check-references.py`. It scans `CLAUDE.md`,
     `rules/*.md`, `agents/**/*.md`, `skills/*/SKILL.md`, and
     `settings.json` for exactly these two reference forms and reports
     anything pointing at a file path or `name:` value that already doesn't
     exist. Empty stdout means the fleet is currently self-consistent — it
     does not mean the file you're about to delete is unreferenced. Run it
     again after the deletion (step 4); that second run is the one that
     tells you whether you just created a dangling reference.
2. **Confirm.** For every hit from step 1, decide: does this reference need
   to be updated, or does it die with the file? Three places carry the
   overwhelming majority of references and get checked explicitly, even if
   grep came back empty (grep misses references phrased as prose without a
   path or `subagent_type` marker):
   - `settings.json` — hook entries under `hooks.*` reference `hooks/*.py`
     by literal command string. A retired hook's entry must be removed from
     every matcher block it appears in, not just the top-level list.
   - `rules/model-routing.md` — the model routing table and any worked
     examples that name a specific agent or skill by its identifier.
   - `CLAUDE.md` — the top-level pointers under "Agents" and "Rules"; a
     retired agent or skill mentioned there by name leaves a dangling
     pointer for the next session that reads it cold.
3. **Delete.** `rm` the file (and its directory, for a skill). This is a
   plain filesystem operation — see "Why this does not block" below for why
   that specific fact matters to this procedure's design.
4. **Verify.** Run `python3 scripts/check-references.py` again. Update
   whatever it reports, then run it a third time until stdout is empty.
   Empty stdout is the completion signal for this procedure — there is no
   other gate.

This procedure does not touch `.agent-notes/self-improve-phaseN-*` files or
the `phase-N: done` markers `skills/self-improve` writes to
`~/.claude/.self-improve-progress.md` (AD-10). Those are self-improve's own
run state, frozen so a partially-completed self-improve session can resume
correctly after compaction; a lifecycle retirement reads them only as input
to the monitoring section below, never renames or deletes them.

## Why this does not block

`check-references.py` is report-only and always exits `0`, including when
it finds dangling references. It is never wired into `settings.json` as a
hook, and no `PreToolUse`/`PostToolUse` hook wraps deletion — deliberately
(FD-8). The reason is mechanical, not a policy preference: retiring a file
is `rm`, a shell command, not a `Write` or `Edit` tool call. Claude Code's
`PostToolUse` hooks fire on tool calls; they have no hook point on a bare
shell command that removes a file. A hook that appeared to gate deletion
here would not actually see every deletion — it would see only the subset
of deletions that happened to route through a tool call the hook matches,
and silently miss any plain `rm`, `git rm`, or manual filesystem delete.
That's worse than no hook: a check that looks authoritative but has known
blind spots gives false assurance. Report-only, run-it-yourself is the
honest shape for a check that structurally cannot be made a gate.

## Model and API-surface monitoring (MANAGE 3.2)

Retiring a fleet file is one kind of drift. The other kind this document
is responsible for naming is content going stale in place — specifically,
model IDs, aliases, and pricing assumptions baked into agent frontmatter
and `rules/model-routing.md`'s routing table as Anthropic ships new models.
This lifecycle doc does not build a second mechanism to watch for that; one
already exists.

**Existing mechanism:** `skills/self-improve`'s Phase 1 roster includes
Agent B, scoped to "Model version and API surface changes"
(the Agent B row of the Phase 1 table in `skills/self-improve/SKILL.md` and
its prompt under `### Agent B` in
`skills/self-improve/references/phase1-research-agents.md`). Each
self-improve run, Agent B fetches `code.claude.com/docs/en/model-config`
and the current Anthropic model-migration guide and checks for new
aliases, effort levels, deprecated parameters, and tokenizer changes
against what the config currently assumes.

**Deprecated set:** the set the fleet-drift check compares against agent
`model:` fields is every model ID or alias with status `Deprecated` or
`Retired` on
`https://platform.claude.com/docs/en/about-claude/model-deprecations`,
fetched by Agent B each run (one fetch; Agent B has no fetch cap). Aliases
in Agent B's pre-seeded table are not deprecated by being listed there. See
`skills/self-improve/references/fleet-monitoring-drift.md`.

**Where the finding lands:** every Phase 1 agent, Agent B included, writes
its full output to `.agent-notes/self-improve-phase1-B.md` before returning
(the "Phase 1 completion" paragraph of `skills/self-improve/SKILL.md`). From there it is folded into the
Phase 3 dedup pass at `.agent-notes/self-improve-phase3.md` and surfaces in
the Phase 4 report at `~/.claude/code-review-tasks.md`. (The Agent B
section of `phase1-research-agents.md` itself doesn't restate this path —
the write-destination is defined once, in `SKILL.md`, for all four Phase 1
agents alike.) Agent B's own report line names the deliverable directly:
"recommended model routing table."

**The hazard, named plainly:** `rules/model-routing.md`'s model routing table
carries specific model IDs, aliases, and per-tier pricing commentary. That
content goes stale the moment Anthropic ships a model this repo hasn't
routed to yet — Agent B's job is to notice; updating the table from that
finding is a manual, judgment-driven edit, not something `scripts/
check-references.py` or any hook performs. This document intentionally
does not edit `rules/parallelism.md` — that edit belongs to whoever reviews
Agent B's next finding, informed by what changed, not to a retirement
procedure that has no basis for judging routing decisions.

Lifecycle wires to Agent B rather than duplicating it: no second research
agent, no second fetch of `model-config`, no second output file. The one
open gap is the same one `docs/fleet/monitoring.md` already names for
MEASURE 1.2 — self-improve runs are operator-triggered, not scheduled, so
"periodic" monitoring of model/API drift today means "whenever the
operator invokes it," not a calendar guarantee.

## Agent frontmatter knobs (S-150)

Verdicts recorded 2026-11-30 against
`https://code.claude.com/docs/en/sub-agents` (fetched that day). No agent
frontmatter changed: a knob is applied only on measured evidence, and none
was measured in this run.

- **`omitClaudeMd`: defer.** The field (v2.1.271+) starts a subagent without
  the user, project and local CLAUDE.md files; the doc row does not say it
  omits `rules/`. CLAUDE.md is 37 lines here and `rules/` is 1160, so the
  saving per spawn is small next to what still loads. CLAUDE.md does load
  into subagents by default, so the knob is relevant for read-only agents
  that take everything from the delegation prompt. Revisit with a headless
  token comparison on one read-only agent; `agent.frontmatter.schema.json`
  must accept the key first.
- **`maxTurns`: reject for now.** The doc gives no default. At the limit the
  subagent returns output marked partial (v2.1.246+) and can be resumed. No
  live agent has a recorded runaway, so a cap has no number to be set from.
  Revisit if `logs/hook-events.jsonl` shows a subagent that needed stopping.
- **`isolation: worktree`: reject for fleet agents.** The worktree copy
  branches from the default branch, not the parent session's `HEAD`, so an
  agent working a mission brief on a feature branch would not see that
  branch's earlier task commits. Mission briefs also rely on one shared tree
  with disjoint write-sets and orchestrator commits. Revisit for a read-only
  or default-branch-only agent, where the base-branch behaviour is harmless.

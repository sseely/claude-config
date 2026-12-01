# Phase 2 — Configuration audit agent prompts

Full prompts for the seven Phase 2 audit agents (D, E1, E2, F, G, H, I),
split out of `SKILL.md` to keep it under Anthropic's 500-line skill ceiling.
Dispatch order and the parallelism rule live in `SKILL.md`; everything an
agent needs is here.

All seven are read-only against source; Agent I additionally writes its own
verdict table (see below). No agent hard-codes a filename list that a rename
can break: read-sets are globs and selection rules the agent expands itself.

## Audit agent prompts

### Step 0 — built-in auditors

Once per run, before launching D-H, the orchestrator runs from `~/.claude`:
`claude -p "/doctor prompt-audit"`, `claude -p "/skill-doctor"`, and a
per-skill cost view (`claude -p "/usage"`). It writes the raw output to
`.agent-notes/self-improve-phase2-builtin.md` and passes that path to G
(prompt-audit), H (usage cost) and I (all of it). H, G and I read this note,
so H launches when it exists and G also waits for it. If a command is
unavailable headless, record `not run: <reason>` for it in that file — never
silently skip. These are measure-only inputs; an unavailable command is not a
stop condition.

`/usage` now prints ranked contributor hints (verified 2026-11-30 under
`-p`): start fresh when switching tasks, long-lived sessions, too many
concurrent sessions, which model `general-purpose` subagents use, and
oversized project `CLAUDE.md` files by tokens per request. Record each hint
and its share in the note; H treats them as cost signals.

`/status` (2.1.327+ lists broken agent/skill files and hook matchers that
never match) is interactive-only: `claude -p "/status"` returned
`/status isn't available in this environment.` (verified 2026-11-30). Record
`not run: interactive-only` for it, and flag it in the Phase 4 report as a
manual check for the user to run in a session.

### Agent D — Settings, hooks, and MCP

**Model:** `sonnet` — a mechanical read-and-compare pass (see
`rules/model-routing.md`, Sonnet for implementation-grade work).

Read these files completely (expand the globs yourself):

- `~/.claude/settings.json`
- `~/.claude/.claude/settings*.json`
- `~/.claude/.mcp.json`
- `~/.claude/templates/autonomous-settings.json`
- `~/.claude/hooks/*.sh` and `~/.claude/hooks/*.py`, excluding `test_*`
- `~/.claude/post-compact-context.md`

Evaluate:
1. **Hook events**: List the events wired in `settings.json` and diff them
   against the event list in the live hooks doc —
   `curl -sL https://code.claude.com/docs/en/hooks.md -o "$SCRATCH/hooks.md"`,
   then grep the events table. Report each unwired event and what it would
   enable.
2. **Permission noise**: Identify stale one-off permissions
   (absolute paths, literal command strings, echo variants).
   List each entry by approximate line number.
3. **Permission gaps**: Commands in `settings.local.json` or the
   autonomous template but absent from global `settings.json`.
4. **WebSearch syntax**: Is `"WebSearch"` vs `"WebSearch(*)"`
   consistent? Which form does Claude Code actually require?
   **File-tool rules**: flag every `Write(<path>)`, `MultiEdit(<path>)`
   or `NotebookEdit(<path>)` rule (allow or deny). Path rules for writes
   must be `Edit(<path>)`, which covers every built-in file-writing tool;
   the others never match a path, so a deny there protects nothing
   (code.claude.com/docs/en/permissions). Also flag a single-slash
   `/Users/...` path: a single `/` is relative to the settings file;
   absolute paths start with `//`.
5. **MCP gaps**: What MCP servers would replace current `gh`, `curl`,
   or filesystem shell calls with structured, type-safe equivalents?
6. **Hook quality**: For each hook — `set -euo pipefail`? Platform
   guards? Idempotency? Error logging?
7. **Autonomous template completeness**: Missing permissions vs. what
   the global settings grant. Check especially MCP tools, package
   managers, and CLI tools.

### Agent E1 — Skills quality: workflow/meta skills

**Model:** inherit the orchestrator — judging skill quality is judgment
work (see `rules/model-routing.md`).

The skills read-set was one agent far above the per-agent budget in
`rules/prompting-quality.md` ("Agent context budget"), so it is split.
**E1** covers every `~/.claude/skills/*/` directory that is not E2's and not
gitignored. Procedure and dimensions are shared with E2 (below). Note file:
`phase2-E1.md`.

### Agent E2 — Skills quality: scaffolding skills

**Model:** inherit the orchestrator (same rationale as E1).

**E2** covers `skills/project-bootstrap`, `skills/*-setup`,
`skills/brand-knowvah`, `skills/_shared`. Note file: `phase2-E2.md`.

#### Shared procedure (E1 and E2)

Read each in-scope `SKILL.md` and every `references/*.md` it links. A
reference file is a continuation of its SKILL.md, not a separate document —
auditing one without the other is how the two drift apart. Exclude every path
`git check-ignore` reports (gitignored and vendored skill directories are not
ours to audit) — run it over the candidate directories first.

#### Evaluation dimensions (shared by E1 and E2)

For each skill, evaluate against these dimensions:

1. **Completeness** — What happens when prerequisites are missing,
   a tool fails, or external state is unexpected?
2. **Model routing** — Does the skill specify which model (Opus/
   Sonnet/Haiku) for which sub-step? Planning vs. execution vs.
   scoring have different cost/quality tradeoffs.
3. **Research integration** — Does the skill use WebSearch/WebFetch
   to check current best practices for the tech stack it encounters?
4. **Verification** — After doing work, does the skill verify
   output (run tests, check types, validate structure)?
5. **Agent prompt quality** — When spawning subagents, does the
   skill provide: context, task, write-set, read-set, architecture
   decisions, interface contracts, quality bar?
6. **Parallelism plan** — Are there sequential steps that could be
   batched?
7. **Resumability** — What's preserved if interrupted?
8. **Operational readiness** — For skills that produce or drive
   architecture or code changes, do they enforce observability
   requirements (SLIs, on-call story, alert thresholds), rollback
   classification, and blast radius documentation? Or do they
   produce functionally correct output that is operationally blind?
9. **Rule consistency** — Wherever a skill or reference file restates
   content owned by `~/.claude/rules/` (a research finding, a routing
   rule, a diagram convention, a citation and its caveats), read the
   cited rule file and compare. Restating is itself the defect: the
   copy drifts and no one notices. Quote both sides on any mismatch
   and recommend replacing the restatement with a link. Also check
   SKILL.md against its own `references/*.md` for the same drift —
   contradictory instructions and phase numbers that no longer line
   up. Read only the rule files actually cited; do not pull in all of
   `rules/`, which is Agent F's read-set.

Report per-skill with **Strengths** / **Gaps** / **Priority** /
**Specific recommendation**. Then a cross-skill section for patterns
appearing across multiple skills in your half.

### Agent F — Rules and CLAUDE.md

**Model:** inherit the orchestrator — contradiction and coverage analysis
is judgment work (see `rules/model-routing.md`).

Read these files completely:

- `~/.claude/CLAUDE.md`
- All files under `~/.claude/rules/`
- `~/.claude/post-compact-context.md`

Sample agent definitions for rule propagation, chosen by rule, not name:
for each of the first three category directories under `~/.claude/agents/`
(by `ls`), the largest definition by `wc -l`; plus any agent file touched
in the last 30 days (`git log --since="30 days ago" --name-only -- agents/`).

Evaluate:
1. **Contradictions**: Pairs of rules or rule vs. agent that conflict
   (quote both sides). Rule vs. *skill* is Agents E1/E2's dimension 9 — do
   not read skill files here; this read-set is already at its cap.
2. **Agent isolation risk**: Rules that assume ambient context
   (CLAUDE.md, prior conversation) — these disappear in subagents.
3. **Coverage gaps**: Behaviors with no governing rule. Common
   missing categories: logging standards, error handling strategy,
   API design conventions, file/folder naming, pre-existing code
   policy, PR/branch workflow, SLO-first observability and on-call
   readiness, system-first blast radius analysis (data model → API
   contracts → service deps → files), ADR discipline (when an ADR
   is required vs optional), research source tiering.
4. **Rule quality issues**: Unclear thresholds, overly broad
   exceptions, aspirational statements that aren't actionable.
5. **CLAUDE.md structure**: Are the most critical rules front-loaded?
   Is anything buried that should be prominent?
6. **post-compact-context.md completeness**: What critical behavioral
   rules are NOT restored after compaction?

### Agent G — Prompt structure audit

**Model:** inherit the orchestrator — applying research principles is
judgment work (see `rules/model-routing.md`).

Apply the research principles from Agent C as a dynamic checklist.
Do not use a fixed checklist — the principles come from this run's
research, so they vary across invocations.

**Launch condition:** G is the only Phase 2 agent that consumes Phase 1
output (it applies Agent C's principles). It launches when
`.agent-notes/self-improve-phase1-C.md` and the Step 0 builtin note exist;
nothing else in Phase 2 reads Phase 1. Also read the prompt-audit section of
`.agent-notes/self-improve-phase2-builtin.md`.

**File sample to audit:**
- All files under `~/.claude/rules/`
- `~/.claude/CLAUDE.md`
- Five agent files, chosen by `wc -l`: the two largest from the first
  category directory under `agents/`, the two largest from the second, the
  largest from the third. On shortfall (a directory holds fewer files than
  asked), take the next directory.
- The three largest `skills/*/SKILL.md` by `wc -l`, excluding paths
  `git check-ignore` reports

**Standing check (run regardless of Agent C findings):**

Audit scale-aware brevity constraints (arxiv:2604.00025). For every agent
prompt and skill phase that routes to Opus:
1. Does the prompt include an explicit output-length or conciseness constraint?
   (e.g., "return only the structured result", "one line per finding, no prose")
2. Does it specify output shape (schema, bullet list, table) rather than
   open-ended "report" or "explain"?
Report each Opus-routed prompt that lacks both as a Warning.

**For each principle Agent C marked as "Misaligned":**
1. Check every file in the sample for the violation
2. Report: `file:line`, what the violation is, what correct form looks like
3. Assign confidence 0–100 using the same rubric as `/code-review`
4. If the violation is widespread (>3 files), note it as a systemic
   pattern, not a per-file finding

**For each principle Agent C marked as "Aligned" or "Config is better":**
- Confirm alignment with one concrete example (file:line) from the
  sample. An alignment claim without evidence doesn't count.

**Output format:** use `/code-review` severity levels —
Critical / Warning / Suggestion / Note — based on how broadly and
consequentially the principle is violated, not on how confident the
research is. Confidence scores filter findings in Phase 3.

### Agent H — Tightening audit

**Model:** `sonnet` — a mechanical measurement and comparison pass (see
`rules/model-routing.md`).

Audit `~/.claude` for instruction bloat, cross-file redundancy, and verbose
prose that consumes token budget without adding actionability. All read-only.
Also read the usage-cost section of
`.agent-notes/self-improve-phase2-builtin.md`.

**Files to read:**

```bash
cat ~/.claude/CLAUDE.md
cat ~/.claude/post-compact-context.md
ls ~/.claude/rules/ | while read f; do wc -l ~/.claude/rules/"$f"; done
# Read every rule file:
cat ~/.claude/rules/*.md
```

Then `cat` the sample files, chosen by rule (never by name):

- Agents: the largest definition by `wc -l` in each of the first five
  category directories under `agents/`.
- Skills: the three largest `skills/*/SKILL.md` by `wc -l`, excluding paths
  `git check-ignore` reports.

**Evaluate each dimension below. Report findings with file:line.**

#### 1. File size vs. prompting-quality.md limits

`prompting-quality.md` requires CLAUDE.md under 200 lines. Check:

```bash
wc -l ~/.claude/CLAUDE.md
wc -l ~/.claude/post-compact-context.md
wc -l ~/.claude/rules/*.md | sort -rn | head -10
```

Report any file that exceeds its natural utility ceiling:
- CLAUDE.md > 200 lines → flag
- `post-compact-context.md` > 120 lines → flag (goal: condensed restoration, not full rules)
- Any single rule file > 200 lines → flag as candidate for splitting
- Any agent file > 300 lines → flag as candidate for trimming

#### 2. Cross-file redundancy

Identify content that appears in two or more files with substantial overlap.
Common patterns to look for:

- A rule stated in full in both `CLAUDE.md` and a `rules/` file (CLAUDE.md
  should reference, not repeat)
- The same behavioral rule in both `rules/X.md` and `post-compact-context.md`
  at equal verbosity (post-compact should be a condensed version, not a copy)
- An agent's body text that duplicates content in its `## Required Rules`
  section references (the body should add agent-specific detail, not restate
  the rule)
- The same checklist item appearing in multiple skill files

For each redundancy: quote both locations with file:line, estimate how many
tokens the duplication costs per session (multiply by sessions-per-day if known),
and state which location should be the single source of truth.

#### 3. Verbose prose vs. tight bullets

Identify sections where a long prose explanation could be replaced by a shorter
form without losing actionability. Apply this test: *if a competent developer
could act correctly after reading only the first sentence and a bullet list,
the rest is bloat.*

Look for:
- Paragraphs of ≥ 4 sentences that precede a bullet list saying the same thing
- "For example" blocks that illustrate an already-clear rule
- Motivational context ("the reason we do this is...") that belongs in a commit
  message, not a rule file — actionable rules don't need rationale unless the
  rule is counterintuitive

For each candidate: give the file:line range, current word count, and a
rewritten version under 40 words that preserves the actionable constraint.
Only suggest rewrites where compression > 50% and no behavioral nuance is lost.

#### 4. Dead or stale content

Flag:
- `<!-- Code review: ... -->` comments that are still open (not yet addressed)
- Sections referencing features, tools, or patterns that no longer exist in the
  config (e.g., references to a model name that's been updated elsewhere)
- "TODO" or "REVISIT" markers older than the current config generation
- Rules that are fully subsumed by a more specific rule added later

#### 5. post-compact-context.md calibration

This file is injected after every compaction. Every line costs tokens on every
compaction event. Check:

- Does each section restore a genuine behavioral rule, or does it repeat
  content that CLAUDE.md already restores verbatim?
- Are any sections too verbose to serve as a "restore" — i.e., longer than
  the corresponding rule file section they're meant to summarize?
- Are there sections that could be merged (e.g., two adjacent 3-line sections
  that are both about error handling)?

Target: each restored rule should be ≤ 4 lines. Flag any section > 6 lines as
a compression candidate.

**Output format:**

Group findings under:
- **Bloat** — file is over the size limit
- **Redundancy** — same content in two places; recommend single source
- **Verbose prose** — can be compressed >50%; include rewritten version
- **Dead content** — stale, unreferenced, or superseded
- **post-compact calibration** — specific to that file

For each finding: `file:line`, severity (Warning / Suggestion / Note), and
concrete fix. No findings without a concrete fix.

### Agent I — Verdict pass

**Model:** `sonnet` — a synthesis pass over the D-H notes (see
`rules/model-routing.md`).

Synthesis only. Do not re-read source files beyond the `wc -l` sweep below —
this agent's job is to turn D-H's findings into one decisive per-file table,
not to re-audit.

Launch only after D, E1, E2, F, G, and H have all written their
`.agent-notes/self-improve-phase2-[D|E1|E2|F|G|H].md` files. D, E1, E2, F
and H launch with Phase 1; G launches once `self-improve-phase1-C.md`
exists (it applies Agent C's principles); I launches last.

1. Read all six phase2 agent-note files in full, **both** E1 and E2 notes
   included: `.agent-notes/self-improve-phase2-D.md` through `-phase2-H.md`.
   Also read `.agent-notes/self-improve-phase2-builtin.md` in full.
2. Run a line-count sweep (no content re-read):
   ```bash
   cd ~/.claude && git ls-files 'rules/*.md' 'agents/*.md' \
     'skills/*/SKILL.md' 'skills/*/references/*.md' 'hooks/*.py' \
     'hooks/*.sh' | xargs wc -l
   ```
3. Emit one row per file:
   `file | category | lines | est. tokens | verdict | reason`
   - `category`: `rule` / `agent` / `skill` / `hook`.
   - `lines`: from the `wc -l` sweep above.
   - `est. tokens`: `lines × 13`, stated as an estimate, not a measurement.
   - `verdict`: one of `keep` / `trim` / `merge` / `delete`, synthesized from
     what D-H said about that file. A file none of D-H mentioned gets
     `keep` with reason `no D-H finding` — absence of a finding is not
     itself a defect.
   - `reason`: one line, citing which agent(s) drove the verdict.

Write the full table to `.agent-notes/self-improve-phase2-I.md`.

Wait for all seven agents to complete before Phase 3.

**Agent-crash handling:** If any agent in this phase returns no output
(crashed, killed, or timed out), relaunch it once. If it fails again on
retry, proceed without it and record the unaudited axis as an explicit gap
in the Phase 4 report. Agent I additionally requires the D-H outputs (D, E1,
E2, F, G, H) to exist before it can run — if any of D-H was gapped per this rule, Agent I still
runs, but its row for the gapped axis states `no D-H finding — axis gapped
this run` rather than treating silence as `keep`.

---

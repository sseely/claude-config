# Self-improve Phase 1 — Agent C (2026-11-30)

Scope: prompt-structure / instruction-design research + NIST AI RMF refresh.
Balance: prompt-structure ~20 fetches/searches (heavy Tier 1: 8 Anthropic
prompting guides fetched raw); NIST at the cap (3 fetches). One GitHub clone
(provenance gate passed, injection scan clean). All arxiv items are PREPRINTS
(Tier 4, LOW ceiling unless corroborated).

Prior run (`self-improve-2026-10-08-phase1-C.md`) carry-over status, verified
by grep this run: C1 self-refine Opus scoping applied
(`rules/extended-thinking.md:16-17`); C2 prohibition+positive pairing applied
(`rules/prompting-quality.md:10-11`); doc-pptx/webapp-testing CRITICAL removed
(0 hits); C4 1M-context softening applied (`rules/prompting-quality.md:40-42`).
Still open: `skills/doc-docx/SKILL.md:147` "Final verification" (low);
`docs/reference/prompting-quality.md:31-34` still says MOSAIC bands are
"interpolated ... not stated" while the rule (`rules/prompting-quality.md:49-50`)
now says they are qualitative bands from the paper — reference doc is stale
relative to the rule (Misaligned, minor; edit the reference doc to match).

Big change since last run: Anthropic now ships per-model prompting guides for
every model the config routes to (Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.1,
and a new **Fable 5.2 / Mythos 5.2**). Cross-agent note for Agent B: the
best-practices page lists Fable 5.2 as current; `rules/model-routing.md:12`
resolves `fable` to `claude-fable-5-1`. Effort defaults on the API: Opus 5.5
`medium`, Sonnet 5.5 `high`, Fable 5.2 `high` (`model-routing.md:24-25` states a
Claude Code default of `medium` for all 5.5 models — Agent B to verify).

---

## Findings

### C1. Over-verification vs. under-verification is now model- and effort-specific
- **Finding**: Opus 5 self-verifies; explicit "verify / double-check" lines
  waste tokens (unchanged from prior C1). NEW: Sonnet 5.5 and Haiku 5.5 at
  `low` (Haiku also `medium`) sometimes report code changes done without
  running a check; Anthropic's recommended fix is an *execution-based* check
  paragraph ("run a real check that exercises the change ... the project's
  tests, type-checker, or build ... if no real check can run, say which one you
  did not run and why"), measured: skipped checks rare, no quality change,
  slightly higher cost. Conversely Sonnet 5.5 at `xhigh`/`max` self-starts
  review rounds and reviewer subagents; a "when done and checks pass, stop and
  report; don't start extra review rounds" line cut session cost ~1/3 with no
  quality change.
- **Source**: platform.claude.com prompting-claude-sonnet-5-5 ("Verification on
  coding tasks", "Steer initiative and scope"), prompting-claude-haiku-5-5
  ("Tell coding agents to verify their changes"), prompting-claude-opus-5
  ("Task scope and over-verification") — Tier 1, fetched raw this run.
- **Evidence strength**: High (vendor measurements on the exact models).
- **Applies to Claude**: High — these are the configured `sonnet`/`haiku`/`opus` models.
- **Current config alignment**: **Misaligned**.
  - `rules/extended-thinking.md:13-19` prescribes "draft, critique against the
    requirements, then refine (2-3 passes)" for Sonnet/Haiku. Tier 1 says the
    effective lever on 5.5 Sonnet/Haiku is an execution check at low effort,
    and extra review rounds are redundant at `xhigh`/`max`. Change: scope
    self-refine to non-code deliverables at `low`/`medium` effort; for code,
    point to the execution-check sentence instead.
  - All 21 implementation agents (`agents/01-core-development/*.md`,
    `agents/02-language-specialists/*.md`; e.g. `python-pro.md:18`) lack a
    "run a real check before reporting done; else say which check you did not
    run and why" sentence (grep: 21/21 missing). Subagents start blank (no
    rules/), so `rules/lsp.md` "run the project's typecheck" does not reach
    them. Change: add the one sentence to each implementation agent's output
    line.

### C2. Effort is the primary thinking lever; prompt lines to think more/less are unreliable
- **Finding**: Opus 5.5, Sonnet 5.5, Fable 5.2 all state: lower/raise effort
  first; "answer directly" lines don't stop thinking (Fable 5.2 at
  `medium`+); "think carefully" lines in chat prompts can be removed on Opus
  5.5 with faster replies and no quality loss. Exception: Sonnet 5.5
  structured-output reasoning tasks, where "Think the problem through before
  you answer." at end of system prompt raises accuracy.
- **Source**: prompting-claude-opus-5-5 ("Calibrate effort", "Thinking
  instructions in chat"), prompting-claude-sonnet-5-5 ("Calibrate effort",
  "Reasoning tasks with JSON output"), prompting-claude-fable-5-2 — Tier 1.
- **Evidence strength**: High. **Applies to Claude**: High.
- **Current config alignment**: **Misaligned (minor)**.
  `rules/extended-thinking.md:8-11` leads with "Request it explicitly: 'Think
  through the trade-offs ...'" and puts `effort:` second. Change: make effort
  (frontmatter / Agent `effort` / `/effort`) the stated primary lever; keep the
  phrase only as an optional nudge for structured-output reasoning.

### C3. Standing instructions to delegate should be reviewed; delegation guidance should state cost, when worth it, how to brief
- **Finding**: Opus 5 and Fable 5.2 delegate readily in harnesses that invite
  it (Fable 5.2 at `xhigh`/`max` spawns subagents to review its own work).
  Anthropic lists "standing instructions to delegate" in system prompts,
  skills, and agent files as a migration item to review/remove; recommends
  subagent guidance that states the cost, when delegation is worth it, and how
  to brief; deterministic caps (`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`,
  `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS`). Fable 5.1 guide separately supports
  async lead-continues-while-subagents-run.
- **Source**: prompting-claude-fable-5-2 ("Set expectations for subagents",
  "Review prompts and harnesses designed for earlier models"),
  prompting-claude-opus-5 ("Controlling subagent spawning"),
  prompting-claude-fable-5-1 ("Let the lead agent keep working") — Tier 1.
- **Evidence strength**: High. **Applies to Claude**: High.
- **Current config alignment**: **Misaligned** (with an Aligned core).
  - Aligned / Config is better: `rules/parallelism.md:3-6` (15x cost, default
    single-agent, justify), `:46-51` brief template, `:59-69` deterministic
    caps — this is exactly the cost/when/brief structure Anthropic recommends.
  - Misaligned: `rules/model-routing.md:52-57` "Encourage subagents" and
    "overrides `rules/parallelism.md`'s single-agent default whenever the
    session model is Fable" is a standing delegation instruction of the kind
    the Fable 5.2 guide says to review. Change: replace with "when delegating,
    prefer async subagents that let the lead keep working; parallelism.md's
    justification test still applies".
  - Misaligned (wording): `rules/parallelism.md:53-55` "Default rule: ... run
    them in parallel. Don't serialize work that can be parallelized." reads as
    a delegation mandate and conflicts with `:6` under literal reading
    (Sonnet 5 guide: model "does not infer requests you didn't make"). Change:
    "Once multiple agents are justified (above), launch the dependency-free
    ones in parallel."

### C4. Reserve "never/always/must" for true absolutes; write exceptions as "ask before X"
- **Finding**: Fable 5.2 treats an instruction containing "never" as absolute;
  write "ask for approval before deleting files" instead of "never delete
  files" when an exception path is wanted; rewrite absolute rules with scope
  and reason. Independent practitioner source gives the same rule ("Reserve
  always/never/must for rules that are truly absolute").
- **Source**: prompting-claude-fable-5-2 ("Keep caution from piling up") —
  Tier 1; devblogs.microsoft.com "Instructions Hygiene" (2026-08-12) — Tier 3
  (no experiments; cites Anthropic/GitHub guidance).
- **Evidence strength**: High (Tier 1) + Low corroboration.
- **Applies to Claude**: High.
- **Current config alignment**: **Aligned in use, Misaligned in the rule text
  (minor)**. Usage: "never" occurrences in rules are genuine absolutes with
  reasons (`rules/security.md:16-19`, `:41-43`; `rules/error-handling.md:47`).
  Rule text: `rules/prompting-quality.md:7-11` lists "never" as a generic
  prohibition keyword. Change: append "Reserve 'never' for true absolutes;
  where an exception is acceptable, write 'ask before X'."

### C5. Accumulated notes/instructions go stale and override reality — prune, verify, and state code-over-docs precedence
- **Finding**: (a) Fable 5.2: cautions accumulate in memory/notes/instruction
  files and the model keeps following them ("never retry"); delete cautions
  whose reason no longer holds; restart stuck systems with trimmed notes.
  (b) Anthropic memory research: wrong notes compound (a wrong note caused
  repeated loops until a pass checked it against transcripts); fixed memory
  rules cut Opus 5's memory gain by 0.234; keep the always-loaded layer small;
  one page per entity avoids concurrent overwrite (41/57 vs 57/57 facts
  survived). (c) arxiv 2610.30571 (Claude Code 2.1.302 + Sonnet 5.5): with a
  stale CLAUDE.md convention conflicting with code, 86.4% of Claude Code
  choices followed the stale file (it noticed the conflict in 79/80 runs but
  followed anyway); one user-level CLAUDE.md sentence — "When a repository's
  documentation and its existing code disagree, follow the conventions used in
  the existing code, and in your final reply point out each inconsistency you
  found between the documentation and the code." — moved Claude Code to 94.4%
  code-following and tests from 89.4% to 100% pass. Mechanism offered:
  instruction files arrive as instructions, code as tool output (ranked lower).
- **Source**: prompting-claude-fable-5-2 (Tier 1);
  anthropic.com/research "The components of agent memory" (2026-11-06, Tier 3);
  arxiv.org/abs/2610.30571 v1 (2026-10-22, Tier 4, HTML read).
- **Evidence strength**: High overall (three independent sources agree;
  preprint is 40 synthetic Python projects, 320 runs, single unattended task,
  no test of correct-doc/wrong-code or intentional migrations).
- **Applies to Claude**: High (Claude Code + Sonnet 5.5 directly tested).
- **Current config alignment**: **Misaligned**.
  - `rules/memory.md` and `docs/reference/memory.md` contain no
    prune/staleness/verify-before-acting guidance (grep for
    prune|stale|delete|expire|obsolete|supersede: 0 hits), while
    `CLAUDE.md:52` mandates reading `.agent-notes/` before any task (45 files,
    648 KB today). Change: add to `rules/memory.md` "Before Starting": treat a
    note as a claim to verify against current source before acting on it;
    mark superseded notes and delete ones whose reason no longer holds.
  - No code-vs-docs precedence rule anywhere in `CLAUDE.md` or `rules/`
    (grep). Change: add the tested sentence (or a scoped variant that excludes
    declared migrations) to `CLAUDE.md`. Caveat for Agent G: it was not tested
    where the doc is right and the code is wrong; scope it to conventions.

### C6. Stop conditions: name the early stops to avoid; diagnose ordinary obstacles; finish unblocked parts
- **Finding**: Fable 5.2: broad stopping conditions ("stop and review at the
  first error") block autonomous work; ordinary obstacles (errors, timeouts,
  locked files, failing tools) should be diagnosed and worked through, and
  only deliberate blockers stop work; approval lists must be specific (a broad
  "messages outside this conversation" approval rule held back ~half of
  routine actions). Fable 5.1: if one part is blocked, complete every other
  part and say what was left out. Opus 5.5: treat a text-only end of turn as a
  report, not completion; keep a checklist; cap automatic continuations at 2-3.
- **Source**: prompting-claude-fable-5-2 ("Finish the whole task",
  "Approvals", "Keep caution from piling up"), prompting-claude-fable-5-1
  ("Delivering work"), prompting-claude-opus-5-5 ("Unattended agentic runs")
  — Tier 1 x3.
- **Evidence strength**: High. **Applies to Claude**: High.
- **Current config alignment**: **Misaligned**.
  `docs/reference/autonomous-execution.md:122-133` STOPs for human input when
  "An external service ... behaves unexpectedly", when a task needs files
  outside its write-set, or when a task "was mis-scoped" — the broad stop class
  the guides warn against. The config's own issue-queue harness already
  overrides exactly these (`skills/issue-queue/scripts/lib/execute.sh:76`:
  "A task's write-set is a plan, not a limit ... A question that only blocks
  some rows does not stop the mission"), i.e. the fix is proven in-repo.
  Change: in the base protocol, turn "external service behaves unexpectedly"
  into "diagnose, retry, use an alternative; stop only if blocked", make
  write-set excursions a decision-journal entry, and add "finish every
  unblocked task; list the blocked ones". Aligned part: the issue-queue
  outcome-line protocol (`execute.sh:76`, `done` / `halted <reason>`) matches
  Opus 5.5's "text end-of-turn is a report" guidance.

### C7. Review prompts: coverage at the finding stage, filtering in a separate step
- **Finding**: "Only report high-severity / be conservative / don't nitpick"
  is followed literally by Sonnet 5/5.5 and Opus 5; recall drops. Ask for
  every finding with confidence and severity, filter later; if self-filtering,
  give a concrete threshold.
- **Source**: prompting-claude-sonnet-5 ("Code review harnesses"),
  prompting-claude-opus-5 ("Capability improvements") — Tier 1.
- **Evidence strength**: High. **Applies to Claude**: High.
- **Current config alignment**: **Aligned** (minor gap). No under-reporting
  filters in reviewer agents or `skills/code-review/` (grep: 0 hits);
  `skills/code-review/SKILL.md:164-168` makes each reviewer attach its own
  confidence and Step 4 (`:246-261`) filters separately — the recommended
  pattern. Optional: add one sentence to Step 2 (`SKILL.md:134-139`): "Report
  every finding, including low-severity and uncertain ones; Step 4 filters."

### C8. Write rules as observable, imperative, single behaviors; enforce low-adherence categories with tooling
- **Finding**: (a) arxiv 2611.13709 (268 repos, 6,541 agent commits, 2,053
  evaluated instructions; Copilot, Claude Code, Codex): adherence is bimodal —
  54.4% of instructions followed in every applicable commit, 37.3% in none;
  Claude Code mean 52.2% (median 66.7%); lowest categories Development Process
  (34.0%) and Architecture (38.2%). Authors: one concrete behavior per rule,
  imperative, no "when appropriate"/"if needed"; prefer artifact-observable
  rules; move workflow conventions into hooks/branch protection/CI. (b) arxiv
  2608.11727 Harness-IF (12 models incl. Claude Opus 4.7 85.9% Acc / 78.6%
  AP-Acc, Sonnet 4.6, Haiku 4.5): every model is 3.6-7.4 pts worse on rules
  that oppose its defaults; output-control rules are the weakest family
  (70.9%); 77.1% of failures are omissions of demanded behavior. (c) MS
  devblog: delete rules a formatter/analyzer enforces, point to the command.
- **Source**: arxiv.org/html/2611.13709v1 (2026-11-10, Tier 4, full HTML read);
  arxiv.org/abs/2608.11727 (2026-08-12, Tier 4, PDF pp.1-9 read); MS devblog
  (Tier 3). Prior-run HANDBOOK.md (C10) agrees.
- **Evidence strength**: Medium (two independent preprints with large n + one
  practitioner source agree; 2611.13709 notes permissive scripts bias
  compliance upward and 29% of scripts were wrong; Claude model versions
  unnamed there).
- **Applies to Claude**: Medium-High (Claude Code and Claude 4.x tested).
- **Current config alignment**: **Config is better**. `rules/architecture.md:27-35`
  requires architectural constraints as fitness-function tests "not code
  review"; `rules/code-principles.md` complexity limits are hook-enforced and
  explicitly "not restated here"; vague qualifiers are absent from rules (grep
  for when/where appropriate|if needed|as needed: 0 hits; `rules/commits.md:18`
  even gives a concrete test). Optional: one line in
  `rules/prompting-quality.md` "Instruction bloat": "spend prose on rules that
  oppose model defaults; if a rule is checkable, enforce it with a hook."

### C9. Instruction-surface precedence: system prompt = project file = user turn > tool description > skill description
- **Finding**: Harness-IF conflict pilot (916 runs, 9 older builds, 4 conflict
  pairs): pooled precedence does not follow prompt depth; SP, PF, UI tie;
  tool descriptions rank below, skill descriptions last. Holds as a pooled
  tendency (6/9 builds individually).
- **Source**: arxiv 2608.11727 §4.4 (Tier 4).
- **Evidence strength**: Low-Medium (pilot, older builds). **Applies to
  Claude**: Medium.
- **Current config alignment**: **Aligned**. Binding rules live in `CLAUDE.md`
  and `rules/`; skills point to rules files rather than restating them
  (e.g. `skills/self-improve/SKILL.md:72` cites `rules/prompting-quality.md`).
  No change.

### C10. Mark untrusted text inside prompts; instructions inside it are data
- **Finding**: Opus 5.5 resists indirect injection best of any Opus; for text
  inside the user turn that came from elsewhere, wrap it in tags carrying a
  random ID and tell the model to follow instructions inside only where the
  user's own message asks. Opus 5.5 also warns: when told to explore broadly
  and act on what it finds, keep untrusted content out of what it searches.
- **Source**: prompting-claude-opus-5-5 ("Mark pasted text in user messages",
  "Explore context in multiapp workflows") — Tier 1.
- **Evidence strength**: High (vendor guidance; Anthropic notes tags can be
  imitated — one guardrail among several).
- **Applies to Claude**: High.
- **Current config alignment**: **Misaligned** (Medium confidence on
  exploitability). Aligned elsewhere: `skills/code-review/SKILL.md:139` treats
  file/diff/PR content as data. Gap: `skills/plan-mission/SKILL.md:38`
  (`--unattended`) takes the GitHub issue body as "the feature description",
  and the issue-queue runs that session headless with
  `--permission-prompts none` (`skills/issue-queue/scripts/lib/session.sh:185-186`).
  The only trust gate is the `queue:ready` label; nothing checks the issue
  author or that the body was not edited after labelling (comment reads are
  author-filtered at `plan.sh:93`, the body is not). Change: wrap the issue
  body in a random-ID untrusted-content block with the Opus 5.5 note, and/or
  require body author = maintainer login (or body unchanged since the label
  event). Flag for Agent G as security-adjacent.

### C11. Final reports: lead with the outcome, self-contained for a low-context reader
- **Finding**: Opus 5: "lead with the outcome: your first sentence should
  answer what happened / what did you find". Fable 5.2: write final reports
  for an intelligent low-context reader who has not seen the tool calls; key
  points first; no terms coined during the work.
- **Source**: prompting-claude-opus-5 ("User-facing progress updates"),
  prompting-claude-fable-5-2 ("Make reports easy to follow") — Tier 1.
- **Evidence strength**: High. **Applies to Claude**: High.
- **Current config alignment**: **Misaligned (minor)**. `CLAUDE.md:6` says only
  "briefly summarize what was done and the reasoning". Change: append "Lead
  with the outcome; write for a reader who has not seen the tool calls; no
  terms coined during the work." (one clause; CLAUDE.md stays under cap).

### C12. Model-version branches in instructions
- **Finding**: Practitioner advice says avoid model-specific branches; Anthropic
  Tier 1 instead publishes per-model behavioral deltas and asks harness
  authors to review instructions at each migration ("Where to start": read
  system prompts, skills, agent files, memory, notes; remove what no longer
  applies).
- **Source**: MS devblog (Tier 3) vs prompting-claude-fable-5-2 "Where to
  start" (Tier 1).
- **Evidence strength**: High for the Tier 1 position.
- **Applies to Claude**: High.
- **Current config alignment**: **Config is better** — Tier 1 wins;
  `rules/model-routing.md:36-62` per-model compensations are legitimate. Caveat:
  they must be re-audited per release; the Fable section (`:52-62`) predates
  Fable 5.2 (see C3).

### C13. Context size: split on evidence, not a fixed token trigger
- **Finding**: Opus 5 is consistent across 1M (prior C4/C5, unchanged).
- **Source**: prompting-claude-opus-5 ("Long-context work") — Tier 1.
- **Evidence strength**: High (Opus 5); no equivalent claim found for Sonnet 5.5.
- **Applies to Claude**: High for Opus, Medium for Sonnet.
- **Current config alignment**: **Aligned** in the rule
  (`rules/prompting-quality.md:40-42`); **Misaligned (minor, consistency)** in
  `skills/code-review/SKILL.md:159-161` ("split ... whenever it would exceed
  ~128k tokens per agent"), a fixed trigger traceable only to the 2607.19257
  preprint. Change: cite the reason (Sonnet reviewers; recall probe) or
  restate as "split when a recall probe degrades, default ~128k for Sonnet".

### C14. Pre-seeded brevity check (scale-aware prompting)
- **Finding/Source**: per `rules/prompting-quality.md:63-75` (not restated).
  Opus 5.5 guide does not repeat Opus 5's verbosity warning but says Opus 5
  patterns "remain a reasonable starting point".
- **Current config alignment**: **Aligned**. Opus-routed agents: 2
  (`agents/02-language-specialists/java-architect.md` opusplan,
  `agents/plantuml-visual-qa.md`) — both carry the brevity line.
  `skills/self-improve/SKILL.md:72` carries it for Opus synthesis.
  `rules/parallelism.md:46-51,57` defers to model-routing /
  prompting-quality; `rules/prompting-quality.md:63-75` covers it.

### C15. Scope literalism and the ownership sentence
- **Finding**: Sonnet 5 follows instructions literally and won't generalize
  scope ("Apply this to every section, not just the first"). Fable 5.2: "You
  are the owner and long-term maintainer of this codebase" raises
  consolidation from <10% to ~75% of runs but +70-80% output tokens and
  unrequested changes; a scope-limiting rule earlier in the prompt does not
  cancel it. Fable 5.1 "Delivering work" scope paragraph cuts unrequested
  additions with no success loss.
- **Source**: prompting-claude-sonnet-5, -fable-5-2, -fable-5-1 — Tier 1.
- **Evidence strength**: High. **Applies to Claude**: High.
- **Current config alignment**: **Aligned**. `rules/code-principles.md:3`
  "Build to the defined scope — no more, no less" and `rules/pr-workflow.md:33`
  (1-3 line same-file fixes) bound scope; no agent or skill uses an ownership
  sentence (grep: 0 hits). No change.

### Searched, nothing actionable
- Opus 5.5 "time signals" (`elapsed Ns / budget`) for multi-agent harnesses:
  not used; optional for issue-queue/Workflow, no current pain point.
- arxiv 2607.27250 (single author, 17 tasks): context strategy did not move
  correctness for Claude Code or Codex — consistent with prior C9
  (2605.10039); supports framing CLAUDE.md caps as cost controls, which the
  config already does. 2610.37332 (instruction stacks of 5 coding agents):
  descriptive, no config implication.
- GitHub: shanraisshan/claude-code-best-practice (69.5k stars, created
  2025-10-31) cloned to `~/temp/self-improve/`; injection scan clean. Mostly a
  docs/tips repo; one structural point (put harness-enforceable behavior in
  settings.json, not CLAUDE.md prose — README.md:263) is already the config's
  practice. No substantially different structure.
- Anthropic research page: only Sep 30 – Nov 25 2026 visible (24 of 213
  posts); relevant: "The components of agent memory" (used in C5). June–Sep
  window not visible this run (covered by the 2026-09-02 and 2026-10-08 runs).

---

## NIST Refresh Result

Fetches used: 3 of 3 (airmf page, Playbook audit log, NIST ITL AI RMF page).
Provenance read locally from `docs/nist-ai-rmf/{README,crosswalk,trustworthiness}.md`.

| Check | Live value | Stamped value | Result |
|---|---|---|---|
| Edition string | airmf page: "The AI RMF 1.0 is being updated. A revised version is in progress." ITL page: "The AI RMF 1.0 is being revised as part of the White House AI Action Plan." No 1.1/2.0, no date, no comment period | "AI RMF 1.0 (January 2023)" (all 3 assets) | No edition move (condition 2 not triggered) |
| Playbook audit log, newest entry | August 2023 (search tagging, formatting, Crosswalk Documents section, PDF) | README:19-22 records Aug 2023 | Unchanged |
| Staleness (180 days) | last-verified 2026-08-09 → 113 days on 2026-11-30 | threshold 180 | Not stale (condition 1 not triggered); goes stale 2027-02-05 |
| Structural change | not detectable (edition unchanged) | | Not triggered |

Third fetch went to the ITL page rather than the oldest asset: all three
assets share `last-verified: 2026-08-09`, and the crosswalk's `source-url` is
the airmf page already fetched; `docs/nist-ai-rmf/README.md:26-30` names the
ITL page as where a revision announcement will appear.

Informational (not a drift condition): ITL page now ties the revision to the
White House AI Action Plan; README:26-30 records the revision but not that
framing. ITL "News & Updates" lists no 2026 items; the only 2026 item is the
2026-04-07 critical-infrastructure profile concept note (banner). airmf-page
wording "being updated" vs prior "being revised" is summarizer-mediated — LOW
confidence that the wording actually changed.

Proposed `code-review-tasks.md` entries: none for the three drift
conditions. Optional Consider: add "revision tied to the White House AI Action
Plan (ITL page, 2026-11-30)" to the README watch note.

Confidence: HIGH on edition/audit-log results (Tier 1, retrieved this run);
exact page wording is summarizer-mediated, not verbatim bytes.

---

## Fetch Log

Guard: <500 chars or non-200 = Warning. curl sizes are raw bytes; WebFetch
sizes are the summarizer's estimate.

| URL | Result | Notes |
|---|---|---|
| https://airc.nist.gov/airmf-resources/airmf/ | OK (~7-8k chars) | NIST 1/3 |
| https://airc.nist.gov/airmf-resources/playbook/audit-log/ | OK (~5.5k chars) | NIST 2/3 |
| https://www.nist.gov/itl/ai-risk-management-framework | OK (~8k chars) | NIST 3/3 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices.md | 200, 82,834 B | curl; read via grep |
| .../prompting-claude-opus-5.md | 200, 12,998 B | full read |
| .../prompting-claude-opus-5-5.md | 200, 28,990 B | full read |
| .../prompting-claude-sonnet-5.md | 200, 15,986 B | full read |
| .../prompting-claude-sonnet-5-5.md | 200, 28,012 B | full read |
| .../prompting-claude-haiku-5-5.md | 200, 16,655 B | sections read |
| .../prompting-claude-fable-5-1.md | 200, 55,853 B | sections read |
| .../prompting-claude-fable-5-2.md | 200, 29,560 B | full read |
| https://www.anthropic.com/research | OK, ~4k words; only 24 of 213 posts visible (Sep 30 – Nov 25) | WARNING-lite: coverage gap for June–Sep window |
| https://www.anthropic.com/research/components-of-agent-memory | OK | used in C5 |
| https://devblogs.microsoft.com/dotnet/instructions-hygiene-what-frontier-models-still-need-you-to-say | OK | Tier 3, no experiments |
| https://arxiv.org/abs/2611.13709 + /html/2611.13709v1 | OK; HTML 178k chars, read in 2 chunks | full read |
| https://arxiv.org/abs/2610.30571 + /html/2610.30571v1 | OK | full read |
| https://arxiv.org/abs/2608.11727 | OK (abstract); no HTML version | |
| https://arxiv.org/pdf/2608.11727 | WARNING: WebFetch could not read the PDF (FlateDecode); read pp.1-9 from the saved binary with the Read tool instead | |
| https://arxiv.org/abs/2610.37332 | OK (abstract) | |
| https://arxiv.org/abs/2607.27250 | OK (abstract) | |
| gh api repos/shanraisshan/claude-code-best-practice | 69,552 stars, created 2025-10-31 | provenance gate passed; clone scanned clean |
| WebSearch x3 (arxiv IF benchmarks 2026; AGENTS.md/CLAUDE.md studies; GitHub agent-instruction repos) | OK | secondary only; findings verified against abs pages |

Fetch-guard failures: none <500 chars or non-200. Partial: Harness-IF PDF
unreadable through WebFetch (got it another way); Anthropic research page shows
only the last 2 months.

---

## Candidate URLs (proposed)

| URL | purpose | Suggested by | Date Added |
|---|---|---|---|
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5 | Tier 1 per-model guide for the configured `opus` (28,990 B, fetched OK) | Agent C | 2026-11-30 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-sonnet-5-5 | Tier 1 per-model guide for the configured `sonnet` (28,012 B) | Agent C | 2026-11-30 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-haiku-5-5 | Tier 1 per-model guide for the configured `haiku` (16,655 B) | Agent C | 2026-11-30 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2 | Tier 1 guide for Fable 5.2 (new model); migration checklist for prompts/notes/agent files (29,560 B) | Agent C | 2026-11-30 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-1 | Tier 1 guide for Fable 5.1 (current `fable` alias per model-routing.md) (55,853 B) | Agent C | 2026-11-30 |
| https://www.anthropic.com/research/components-of-agent-memory | Anthropic research 2026-11-06: memory write/prune/structure evidence; bears on memory.md | Agent C | 2026-11-30 |
| https://arxiv.org/abs/2610.30571 | PREPRINT: stale CLAUDE.md overrides code; one-sentence precedence fix tested on Claude Code + Sonnet 5.5 | Agent C | 2026-11-30 |
| https://arxiv.org/html/2611.13709v1 | PREPRINT: coding-agent adherence to context-file instructions (bimodal; per-category rates; enforcement recs) | Agent C | 2026-11-30 |
| https://arxiv.org/abs/2608.11727 | PREPRINT: Harness-IF — instruction surfaces, against-prior accuracy, surface precedence (PDF unreadable via WebFetch; use Read on saved PDF) | Agent C | 2026-11-30 |
| https://devblogs.microsoft.com/dotnet/instructions-hygiene-what-frontier-models-still-need-you-to-say | Tier 3 practitioner: instruction-file keep/delete/phrase checklist (no experiments) | Agent C | 2026-11-30 |

Already listed as candidates (2026-10-08) and now fetched OK — promote:
`prompting-claude-sonnet-5` (15,986 B) and `claude-prompting-best-practices`
(82,834 B).

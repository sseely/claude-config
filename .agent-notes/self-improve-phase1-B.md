# Self-improve Phase 1 — Agent B (model version and API surface)
Run date: 2026-11-30. Installed Claude Code: 2.1.333. Read-only research. No clones: WebSearch top results were third-party blogs and one gist, none met the provenance gate (anthropics org, or >1000 stars and >6 months of history). The injection grep found 0 hits across all 17 downloaded files.

Prior-run check: the 2026-10-08 findings B1 (Opus 5.5 effort key), B3 (Haiku), the S-028/S-029/S-030/S-031 prose and S-121 (translate.ts) are fixed in the config. `rules/model-routing.md`, `settings.json:391-396`, `skills/plan-mission`, `skills/i18n-setup/scripts/translate.ts:29` and `evals/run_evals.py:35` now carry 5.5-era facts. B5 is also fixed: `onFailure` appears in settings.json and the autonomous template. Those items are not re-reported. `code-review-tasks.md:27-37,82-84,138` still shows them as unchecked `[ ]`. That belongs to the Phase 0 reconcile, not to this note.

Headline change since 2026-10-08: **Claude Fable 5.2 (`claude-fable-5-2`) shipped 2026-11-09.** Claude Code moved the `fable` alias to it in **v2.1.321**, and in the same version `best` began resolving to the same model as `opus`.

## Stale Model References (file:line)

### B1. `rules/model-routing.md:12-13` says `fable`=`claude-fable-5-1` (Warning)
- Evidence: model-config "Model aliases": "the `fable` alias resolves ... to Fable 5.2 everywhere else" (except Claude apps gateway sessions, where it resolves to Fable 5). Version-history row: "v2.1.321 | `fable` resolves to Fable 5.2". CHANGELOG 2.1.321: "Added Claude Fable 5.2 (`claude-fable-5-2`), now the default Fable model — 1M context, $8/$40 per Mtok". models/overview lists the same ID and price.
- Fix: `fable`=`claude-fable-5-2` (v2.1.321+; Fable 5.1 still selectable by ID). Add Fable pricing to line 32-34: Fable 5.2 $8/$40, which is 2x Opus 5.5 (Fable 5.1 was $10/$50).
- Confidence: HIGH (Tier 1, retrieved this run).

### B2. `skills/self-improve/references/phase1-research-agents.md:78,82` alias table is stale (Warning; S-051 only partly fixed)
- `:78` says `best` = "Whatever `fable` resolves to where Fable is available, otherwise `opus`". Since v2.1.321, `best` = "Uses the same model as `opus`" (model-config table and version history).
- `:82` says `fable` "resolves to `claude-fable-5-1` on v2.1.255+". Correct: `claude-fable-5-2` on v2.1.321+. Fable 5.1 itself needed v2.1.257, not .255 (model-config note).
- `:93-95` (`claude-fable-5-1[1m]` picker form): nothing new in the changelog. If the plain-ID example is kept, change it to `claude-fable-5-2`.
- Fix: update both rows. Name 2.1.333 as the verified version.
- Confidence: HIGH.

### B3. `rules/model-routing.md:14-15` per-provider clause is stale (Suggestion)
- Current text: "Bedrock/Vertex resolve older versions and Foundry's `opus` is 4.6".
- Since v2.1.332, Foundry and Google Agent Platform resolve `opus`=Opus 5.5 and `sonnet`=Sonnet 5.5. Bedrock resolves `sonnet`=Sonnet 4.5 and `haiku`=Haiku 4.5. Mantle resolves `sonnet`=Sonnet 5. Every non-API provider resolves `haiku`=Haiku 4.5 (model-config provider table; CHANGELOG 2.1.332 lines on alias changes).
- Fix: "Anthropic API mapping. Other providers lag on `sonnet`/`haiku` (see model-config provider table); pin with `ANTHROPIC_DEFAULT_*_MODEL`."
- Confidence: HIGH.

### B4. `hooks/log-hook-event.sh:18-19` fallback comment (Note; residue of prior S-030)
- The comment says Fable's classifier "rerouted the session to the provider's default Opus".
- Actual routing is by category. For Fable and Opus 5.5, biology flags re-run on Opus 5 and cybersecurity flags on Opus 4.8. For Sonnet 5.5, cybersecurity flags re-run on Sonnet 5 and biology flags end in a refusal (model-config "Automatic model fallback").
- Opus 5.5 and Sonnet 5.5 are now fallback sources too, so a `reason: "fallback"` row is not proof of a Fable session.
- Fix: one-line comment rewording. Confidence: HIGH.

### B5. Citation to the Opus 5 prompting guide in `rules/model-routing.md:38-39` (Suggestion)
- An Opus 5.5 guide exists: `prompting-claude-opus-5-5`. It says "Existing Claude Opus 5 prompts should perform well without changes, and the patterns in Prompting Claude Opus 5 remain a reasonable starting point." So the compensation block stays valid.
- Fix: cite the 5.5 guide alongside. Confidence: HIGH.

## Deprecated Patterns In Config

### B6. Top-level `effortLevel: "high"` (`settings.json:391`) does not reach Fable 5.2, Sonnet 5.5 or Haiku 5.5 (Warning)
- Evidence: model-config "Adjust effort level": a top-level `effortLevel` in user settings "keeps applying ... on Opus 5, Fable 5.1, and earlier models, while Opus 5.5 and models released after it start at their own default". Fable 5.2, Opus 5.5, Sonnet 5.5 and Haiku 5.5 "default to `medium`" in Claude Code.
- The only per-model key is `modelSettings."claude-opus-5-5"` (`settings.json:392-396`). Net effect:
  - `/model fable` sessions run Fable 5.2 at `medium`, but `rules/model-routing.md:8` says `high`/`xhigh`.
  - The `fallbackModel: ["sonnet"]` turns (`settings.json:133-135`) run at `medium`.
- Why it matters: Fable 5.2 "sometimes ends a turn before the work is done ... more often at `low` and `medium` effort", and "`high` suits ... long unattended runs" (whats-new-fable-5-2, prompting-claude-fable-5-2 "Calibrate effort").
- `hooks/autonomous-toggle.sh` sets no model or effort, so interactive mission-brief execution on `fable` (plan-mission SKILL.md:457,493) inherits `medium`. The issue-queue driver is unaffected: it passes `--effort high` (`skills/issue-queue/scripts/lib/session.sh:186`).
- Fix (human-applied, settings.json): add `"claude-fable-5-2": {"effortLevel": "high"}` under `modelSettings`, or run `/effort high` once in a Fable session, which writes the same key. The top-level key is now dead weight for this user; it only reaches Opus 5, Fable 5.1 and older. Either drop it or document that it is a legacy key.
- Confidence: HIGH on the mechanism (Tier 1). MEDIUM that Sonnet 5.5 and Haiku 5.5 count as "released after" Opus 5.5. Their alias versions (v2.1.284, v2.1.293) are later than Opus 5.5's (v2.1.280), and both are listed as `medium`-default.

### B7. Conflict: Fable 5.2 default effort is `high` in the API but `medium` in Claude Code (Note)
- models/overview and the Fable 5.2 guide say the API default is `high`. model-config says the Claude Code default is `medium`.
- This is the same CLI/API split already recorded for Sonnet 5.5. It matters for any code calling the API directly. The claude-api skill users get `high`.
- Confidence: HIGH (both sides are Tier 1).

### B8. Fable 5.2 API breaking changes vs 5.1 (Note; no config hits)
- The four changes:
  - prefix-check 400 when earlier turns or system/tools are edited (beta escape: `thinking.block_binding.prefix_mismatch_behavior: "drop_block"`)
  - thinking blocks readable only by Fable/Mythos 5.2
  - `computer_20251124` rejected (use `computer_toolset_20260801`)
  - advisor tool requires a Fable 5.2 or Mythos 5.2 advisor
- Also: forced `tool_choice` returns 400, and `thinking: enabled/disabled` returns 400.
- "Nothing changes for you if Claude Code ... or the Claude Agent SDK builds your requests." A repo grep found no direct Messages API code targeting Fable; `translate.ts` uses Sonnet 5.5.
- Confidence: HIGH.

### B9. API parameter removal (Note; no config hits)
- `temperature`/`top_p`/`top_k` are removed in API version `2026-10-21` and return 400 for every model on that version (model-deprecations "API parameter deprecations").
- A repo grep found no sampling parameters in scripts or scaffolds. Keep in mind for scaffold templates that pin an `anthropic-version`.
- Confidence: HIGH.

### B10. Opus 4.8 fast mode removed today, 2026-11-30 (Note)
- CHANGELOG 2.1.314: fast-mode requests on Opus 4.8 now return an error.
- A grep for `fast` mode settings in settings.json and templates found 0 hits. No action.

## New Capabilities Unused

1. **`CLAUDE_CODE_SUBAGENT_EFFORT`** (v2.1.316): sets the effort subagents run at when no other source names one. 29 of 38 active agents are `model: sonnet` with no `effort:`. The orchestrator runs on `opus`, and a session-level effort "doesn't apply" to a subagent on another model, so those agents run at Sonnet 5.5's `medium` (sub-agents doc "When a subagent has no effort field or parameter"). That matches the intent of `model-routing.md:23-28`. The env var would give one fleet-wide knob instead of per-file `effort:` edits. Fix: mention it in the model-routing effort note; set it only if a fleet-wide floor is wanted. Confidence HIGH.
2. **Eval harness ignores `effort:` frontmatter** (Suggestion, fidelity gap). `evals/run_evals.py:121-148` parses only `name`/`model`. `_build_claude_cmd` (`:169-185`) passes no `--effort`. So `code-reviewer`, `debugger` and `security-auditor` (frontmatter `effort: high`) are evaluated at the CLI default `medium`, not the level they run at. Fix: parse `effort` and pass `--effort <level>` when present. Confidence HIGH on the code, MEDIUM on score impact.
3. **Anti-early-stop text for headless runs** (Suggestion). The Opus 5.5 guide ("Unattended agentic runs") and the Fable 5.2 guide ("Finish the whole task") both document text-only `end_turn` stops partway through long tasks, and both give a system-prompt addition plus a harness "continue" nudge (cap 2-3). issue-queue runs `claude -p` with PLAN_MODEL=`opus` and EXEC_MODEL=`fable` (`skills/issue-queue/scripts/lib/env.sh:197-199`) and appends policy files. A grep found no such instruction in issue-queue, plan-mission or autonomous-execution, and `.agent-notes/` has no record of an observed early stop. Fix: add the guide's "Finishing work" paragraph to the issue-queue policy default and the plan-mission unattended mode, then measure. Confidence MEDIUM (documented behavior, not observed here).
4. **Fable 5.2 guidance conflicts with the "Fable behavioral compensation" block** (`rules/model-routing.md:52-61`; Suggestion).
   - "Encourage subagents" vs the 5.2 guide: "subagents can account for a large part of what a session costs ... If your system prompt, skills, or agent files tell the model to delegate, review those lines first." It lists "Standing instructions to delegate" among practices to reconsider.
   - The guide also says Fable 5.2 "treats an instruction that contains 'never' as absolute" and that piled-up cautions in notes and memory cause unnecessary approvals ("Keep caution from piling up").
   - "Say who owns the code": with no ownership statement it adds to existing structure rather than consolidating. That fits the repo's minimal-change rules, so no change is needed there.
   - Fix: change "Encourage subagents" to "Delegate when work parallelizes; subagents dominate session cost, so check the subagent model." Keep the rest. Confidence HIGH on the guide text, MEDIUM on the fleet impact.
5. **Per-message effort (beta)** `mid-conversation-output-config-2026-07-01`, **compaction on demand** `compact-2026-09-04`, and **inline tool changes** `inline-tools-2026-09-15`: these matter only for API code the repo scaffolds. Applicability LOW.
6. **Subagent `autoCompactWindow` frontmatter** (v2.1.296): lets long-running research agents compact earlier. 0 uses; low value for the current 38 agents. Confidence HIGH.
7. **issue-queue `REVIEW_MODEL` defaults to `$EXEC_MODEL`** (fable, $8/$40) (`env.sh:199`, `references/config.md:24`). The Opus 5.5 guide reports stronger code review than Opus 5 at half Fable 5.2's price, and model-routing routes source-reading review to sonnet/opus, not fable. Fix: consider a default of `opus`. Confidence MEDIUM (cost/quality trade-off, user's call).

## Recommended Routing Table

Anthropic-API mapping, Claude Code 2.1.333.

| Role | Alias | Resolves to | CLI default effort | Suggested | Ctx | $ in/out per MTok | Use for |
|---|---|---|---|---|---|---|---|
| Orchestrator, planning, review, threat modeling | `opus` (= `best`) | claude-opus-5-5 | medium (user saved `high`) | `high`; `xhigh`/`max` only where measured | 1M | 4 / 20 | Phase 3/5 decisions, code review, missions that need less than Fable |
| Long-horizon autonomous | `fable` | claude-fable-5-2 (v2.1.321+) | medium (API: high) | `high` for unattended runs (save it in modelSettings) | 1M | 8 / 40 (cache read 0.20) | mission briefs, issue-queue exec |
| Implementation, specialists | `sonnet` | claude-sonnet-5-5 | medium | `high` via frontmatter for review/debug/security | 1M | 2 / 10 | 34 active agents |
| Scoring, dedup, exploration | `haiku` | claude-haiku-5-5 | medium | `low`/`medium` | 1M | 0.10 / 0.50 (>100K prompts 0.50 / 2.50) | explore, plan agents, format checks |
| Plan then execute | `opusplan` | Opus 5.5 plan / Sonnet 5.5 exec | n/a | n/a | 1M | blended | java-architect |

Routing doc changes: (a) fable line and pricing (B1); (b) state that Fable 5.2 needs saved `high` for unattended work (B6); (c) Anthropic's own advice is "start with Opus 5.5 for most workloads; Fable 5.2 when Opus at higher effort still falls short" (models/overview). That matches the current "Fable owns long-horizon" row. Keep it and add the 2x price.

## Fleet Drift Check

Per `references/fleet-monitoring-drift.md`. Prior cycle = `.agent-notes/self-improve-2026-10-08-phase1-B.md`.

### Condition 1: Deprecated model still referenced: NO DRIFT
- Deprecated/Retired set (model-deprecations, fetched today):
  - Deprecated: `claude-mythos-preview`, `claude-opus-4-5-20251101`/`claude-opus-4-5`
  - Retired: `claude-sonnet-4-5-20250929`/`claude-sonnet-4-5` (retired today), `claude-opus-4-1-20250805`, `claude-opus-4-20250514`, `claude-sonnet-4-20250514`, `claude-3-7-sonnet-20250219`, `claude-3-5-haiku-20241022`, `claude-3-haiku-20240307`, plus older history entries
- Active `agents/**/*.md` `model:` values: sonnet x34, haiku x2 (explore, plan), opus x1 (plantuml-visual-qa), opusplan x1 (java-architect). No pinned IDs.
- `settings.json`: `model: opus`, `fallbackModel: [sonnet]`, `modelSettings` key `claude-opus-5-5`. `templates/autonomous-settings.json`: `fallbackModel: [opus, sonnet]`.
- `agents-archive/` (74): sonnet 68, opus 2, opusplan 3, haiku 1, no pinned IDs.
- Repo-wide grep for deprecated/retired IDs: only `evals/run_evals.py:33`, a dated probe comment naming `claude-haiku-4-5-20251001`. That ID is still Active, not deprecated, although its "not sooner than Oct 15, 2026" date has passed. Watch it.
- Confidence HIGH.

### Condition 2: Monitoring signal unmeasured >1 cycle: NO DRIFT
- MEASURE 2.4: frontmatter parse rate, inventory divergence and rules budget all have `.agent-notes/fleet-signals.md` rows in both the prior cycle (2026-10-09: 1180 / 137/137 / pass / pass) and the current one (2026-11-30: 1180 / 64/64 / **Hook Tests fail** / pass).
  - 64 = 38 agents + 26 SKILL.md. `cat rules/*.md | wc -l` = 1180 today, matching.
  - The hook-test failure is measured, not unmeasured. Phase 2 Agent D reports 18/19 pass and owns the diagnosis; it is not re-diagnosed here.
- MEASURE 1.2 complexity limits: hook-enforced. `hooks/complexity-ignore` commits in this cycle (e8cce89) and `.agent-notes/issue-queue-global-2026-11.md` show it in effect. The coverage floor and scheduled trigger are pre-declared "unverified intention", so they are out of scope.
- MEASURE 3.1: `docs/fleet/risk-register.md` exists, 125 lines (doc says 123; trivial). It was last changed 2026-09-20, so the register was not re-scored this cycle, but monitoring.md defines no scoring cadence.
- MANAGE 4.1/4.3: qualitative, no numeric signal.
- Doc-accuracy Note: `docs/fleet/monitoring.md:48-49` gives the row format as 4 columns. fleet-signals has 5 since 2026-09-20 (`Inventory Check`). Fix: add the column to the stated format.

## Candidate URLs (proposed)

| URL | purpose | Suggested by | Date Added |
|---|---|---|---|
| https://platform.claude.com/docs/en/models/fable-5-2/overview | Fable 5.2 spec page; curl .md 200, 10418 bytes | Agent B | 2026-11-30 |
| https://platform.claude.com/docs/en/models/fable-5-2/whats-new-fable-5-2 | Fable 5.2 breaking changes, behavior differences, pricing; curl .md 200, 28328 bytes | Agent B | 2026-11-30 |
| https://platform.claude.com/docs/en/models/fable-5-2/migration-guide | Fable 5.1 to 5.2 migration (current "most recent migration guide" for Agent B item 2); curl .md 200, 73830 bytes | Agent B | 2026-11-30 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2 | Fable 5.2 prompting: effort, early stops, ownership, subagent cost, caution pile-up; curl .md 200, 29560 bytes | Agent B | 2026-11-30 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5 | Opus 5.5 prompting: effort calibration, unattended runs, time signals; curl .md 200, 28990 bytes | Agent B | 2026-11-30 |
| https://platform.claude.com/docs/en/api/migration-2026-10-21 | API version 2026-10-21 migration (sampling params removed); curl .md 200, 78752 bytes | Agent B | 2026-11-30 |
| https://platform.claude.com/docs/en/build-with-claude/effort-per-message | Per-message effort (beta); curl .md 200, 18991 bytes | Agent B | 2026-11-30 |
| https://code.claude.com/docs/en/sub-agents | already Agent A row; used by B for subagent model/effort order (curl .md 200, 114129 bytes); no new row needed | Agent B | 2026-11-30 |
| https://claude.com/blog/claude-model-and-effort-level-in-claude-code | Anthropic blog linked from model-config: choosing model and effort in Claude Code; NOT fetched | Agent B | 2026-11-30 |

Registry hygiene for Phase 6:
- The Agent B row `.../about-claude/models/introducing-claude-fable-5-and-claude-mythos-5` now redirects (same domain) to `/docs/en/models/fable-5/overview`. Retarget it, or demote it now that Fable 5.2 exists.
- `.../about-claude/models/overview` redirects to `/docs/en/models/overview`. Same domain, content current (lists Fable 5.2), not stale this run.
- The effort reference (already a candidate) fetched 200, 36912 bytes. model-ids-and-versions (already a candidate) fetched 200, 5684 bytes. Both pass the 500-char bar.

## Fetch Log

| URL | chars | status |
|---|---|---|
| https://code.claude.com/docs/en/model-config.md | 137845 | 200, rich, current (v2.1.332 rows) |
| https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md | 1459004 | 200; scanned 2.1.296-2.1.333 |
| https://platform.claude.com/docs/en/about-claude/models/overview.md | 19617 | 200 via same-domain redirect to /models/overview.md; current |
| https://platform.claude.com/docs/en/about-claude/model-deprecations.md | 14458 | 200 |
| https://platform.claude.com/docs/en/about-claude/models/introducing-claude-fable-5-and-claude-mythos-5.md | 8426 | 200 via same-domain redirect to /models/fable-5/overview.md |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5.md | 12998 | 200 |
| https://platform.claude.com/docs/en/models/fable-5-2/overview.md | 10418 | 200 |
| https://platform.claude.com/docs/en/models/fable-5-2/whats-new-fable-5-2.md | 28328 | 200 |
| https://platform.claude.com/docs/en/models/fable-5-2/migration-guide.md | 73830 | 200 (size and status only, not read) |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2.md | 29560 | 200 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5.md | 28990 | 200 |
| https://platform.claude.com/docs/en/api/migration-2026-10-21.md | 78752 | 200 (not read beyond deprecations cross-ref) |
| https://platform.claude.com/docs/en/build-with-claude/effort.md | 36912 | 200 (not read in depth) |
| https://platform.claude.com/docs/en/build-with-claude/effort-per-message.md | 18991 | 200 (not read in depth) |
| https://platform.claude.com/docs/en/about-claude/models/model-ids-and-versions.md | 5684 | 200 (not read in depth) |
| https://code.claude.com/docs/en/sub-agents.md | 114129 | 200 |
| https://code.claude.com/docs/en/settings-reference.md | 464177 | 200 (modelSettings/effortLevel sections read) |
| WebSearch "Anthropic Claude new model release November 2026" | n/a | ok; Bloomberg Tax headline 2026-11-09 "Anthropic Unveils New Fable, Mythos AI Models" corroborates Fable/Mythos 5.2 (retirement "not sooner than November 9, 2027"). Third-party, headline only |
| WebSearch "Claude Code multi-agent best practices subagent model routing effort 2026" | n/a | ok; Tier 5 blogs only, one stating a wrong subagent model precedence (env var first; doc says per-invocation first). Not used; no repo met the clone gate |

Fetch-guard failures: none. All fetches returned 200 with at least 500 chars. Two registry URLs redirect within platform.claude.com (expected domain), so they are not Warnings. No same-day staleness: models/overview and model-config both reflect Fable 5.2, and WebSearch agrees.

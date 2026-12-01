# Self-Improve Research URLs

Maintained by the self-improve skill. Agents A, B, and C pull their fetch
targets from the relevant section below. After each run, the skill updates
`last-verified` and `status` for each URL that was fetched.

Unreachable or thin URLs are added to `code-review-tasks.md` with a
replacement recommendation. Do not remove entries mid-run — set status to
`unreachable` and let the task file drive the update.

**Status values:** `active` | `unreachable` | `deprecated` | `unknown`

**Thin-content bar (applies to both active retention AND candidate promotion):**
- Agent A URLs: response ≥ 1000 chars, not a redirect stub / login wall / paywall teaser
- Agent B / C URLs: response ≥ 500 chars, same exclusions
A 200 status alone is not sufficient for either retention or promotion.

**Staleness threshold:** `active` entries with `last-verified` older than 90 days
decay to `unknown` on the next run. An `unknown` entry is re-verified before use;
it is not removed. This prevents the trusted set from silently accumulating sources
that were valid once and have since rotted.

Partial verification 2026-11-30 — 70 of 93 active entries fetched this run (Agents A, B, C, X). Not fetched (prior dates kept, all inside their windows): 8 Agent A Anthropic engineering/research posts (time-box); 9 Agent C arxiv rows dated 2026-10-08; NIST AIRC home, Playbook, glossary, 2 DOIs, crosswalks (180-day window). Staleness decay applied: 0 entries (none older than 90 days; NIST none older than 180). Late re-verification 2026-11-30 (T16): effective-context-engineering and trustworthy-agents both fetched 200, above the 1000-char Agent A bar, so their rows are now dated 2026-11-30 and the 2026-12-01 decay no longer applies to them. The next-oldest active Agent A rows (2026-10-08) cross 90 days on 2027-01-06. Unreachable this run: none. Retargeted 2026-11-30: two platform.claude.com same-domain redirects (models/overview, Fable 5 intro -> models/fable-5/overview). Agent X promoted 20 and added 10 candidates earlier today.
Partial verification 2026-10-08 — 38 of 46 active entries fetched.
Not fetched this run (retain prior dates, all within staleness windows): Agent A
effective-context-engineering and trustworthy-agents; Agent B Fable 5 intro doc;
NIST playbook, glossary, 2 DOIs, and crosswalks. Agent A's changelog, hooks,
settings, mcp, skills, sub-agents, and agent-view pages were read only up to
WebFetch's 100k-char truncation (task S-068), which counts as fetched, not
unreachable. Prior header: 2026-09-02 PARTIAL.
Registry edits 2026-10-09 (T18): deduped 19 candidate rows left after promotion; registered raw CHANGELOG.md, settings-reference, model-deprecations; operator-style queries rewritten with an `@domains:` suffix; whats-new w38-w41 curl-checked (all 404).
CAVEAT: on 2026-07-24 the Agent-B models/overview + model-config pages returned
200/rich but STALE content — they did NOT reflect the same-day Claude Opus 5
launch (confirmed live via WebSearch). The fetch-guard cannot detect same-day
staleness; on model-launch days, cross-check the "current model" list against a
fresh WebSearch before trusting these pages.
2026-07-01 scoped delta run: re-verified changelog, model-config, models/overview,
and the new Fable 5 doc (all 200, rich); other Agent A doc pages NOT re-fetched.
Note: platform.claude.com/docs/en/docs/claude-code/* URLs verified 404 on 2026-06-09.
Claude Code docs now live at code.claude.com/docs/en/.
Note: platform.claude.com/docs/en/models/overview verified 404 on 2026-06-10; 200 again on 2026-11-30 (Agent B redirect target) and the Agent B row now points there.

---

## Agent A — Claude Code ecosystem

| URL                                                       | Purpose                                          | Last Verified | Status |
| --------------------------------------------------------- | ------------------------------------------------ | ------------- | ------ |
| https://code.claude.com/docs/en/changelog                 | SECONDARY (rendered page; WebFetch truncates it at 100k chars): use the raw CHANGELOG.md row below as the sole PRIMARY source for release notes | 2026-11-30 | active |
| https://www.anthropic.com/blog                            | SECONDARY/optional: occasional Claude Code launch posts; thin (press newsroom) — use only if the changelog misses a topic | 2026-11-30 | active |
| https://platform.claude.com/docs/en/docs/claude-code/overview   | Core feature overview                            | 2026-06-10    | unreachable |
| https://platform.claude.com/docs/en/docs/claude-code/hooks      | Hook events and configuration                    | 2026-06-10    | unreachable |
| https://platform.claude.com/docs/en/docs/claude-code/settings   | Settings reference                               | 2026-06-10    | unreachable |
| https://platform.claude.com/docs/en/docs/claude-code/memory     | Memory system docs                               | 2026-06-10    | unreachable |
| https://platform.claude.com/docs/en/docs/claude-code/mcp        | MCP integration docs                             | 2026-06-10    | unreachable |
| https://platform.claude.com/docs/en/docs/claude-code/sub-agents | Sub-agent docs                                   | 2026-06-10    | unreachable |
| https://code.claude.com/docs/en/overview                  | Core feature overview — replaces unreachable platform.claude.com URL | 2026-11-30 | active |
| https://code.claude.com/docs/en/hooks                     | Hook events and configuration — replaces unreachable platform.claude.com URL | 2026-11-30 | active |
| https://code.claude.com/docs/en/settings                  | settings scopes and precedence — replaces unreachable platform.claude.com URL | 2026-11-30 | active |
| https://code.claude.com/docs/en/settings-reference        | settings.json key reference (modelSettings, effortLevel, hook fields) — PROMOTED 2026-10-09 (curl .md 200, 419994 bytes) | 2026-11-30 | active |
| https://code.claude.com/docs/en/memory                    | Memory system docs — replaces unreachable platform.claude.com URL | 2026-11-30 | active |
| https://code.claude.com/docs/en/mcp                       | MCP integration docs — replaces unreachable platform.claude.com URL | 2026-11-30 | active |
| https://code.claude.com/docs/en/sub-agents                | Sub-agent docs — replaces unreachable platform.claude.com URL | 2026-11-30 | active |
| https://code.claude.com/docs/en/tutorials                 | Common workflows (page title "Common workflows"; curl .md 200, 18148 bytes) — replaces unreachable platform.claude.com URL | 2026-11-30 | active |
| https://code.claude.com/docs/en/skills                    | Skills config: context: fork, run-in-subagent, disable-model-invocation, frontmatter — PROMOTED 2026-07-24 (Agent A fetched 200/rich) | 2026-11-30 | active |
| https://code.claude.com/docs/en/agent-teams               | Agent teams: parallel teammates, independent context, SendMessage — PROMOTED 2026-07-24 | 2026-11-30 | active |
| https://code.claude.com/docs/en/agent-view                | Background agents: run/monitor many parallel sessions — PROMOTED 2026-07-24 | 2026-11-30 | active |
| https://code.claude.com/docs/en/routines                  | Routines: hosted scheduled/cron + GitHub-event-triggered runs — PROMOTED 2026-07-24 | 2026-11-30 | active |
| https://code.claude.com/docs/en/worktrees                 | Worktree isolation for subagents (isolation: worktree), base-branch selection — PROMOTED 2026-07-24 | 2026-11-30 | active |
| https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents | Anthropic official: how to shape agent context — write/select/compress/isolate; context rot from n² token relationships; system-prompt "altitude"; just-in-time retrieval; compaction, structured note-taking, sub-agent architectures for long-horizon tasks — PROMOTED 2026-09-02 (12.5K chars); re-verified 2026-11-30 (WebFetch 200, article body ~20K chars, curl 207338 bytes) | 2026-11-30 | active |
| https://www.anthropic.com/research/trustworthy-agents      | Anthropic official research on trustworthy agent design: human control (granular permissions, Plan Mode), value alignment, secured interactions (prompt-injection defenses), transparency, privacy — PROMOTED 2026-09-02 (7.8K chars); re-verified 2026-11-30 (WebFetch 200, article body ~11K chars, curl 176588 bytes) | 2026-11-30 | active |
| https://www.anthropic.com/research/multiagent-systems | Anthropic official (Aug 2026): multiagent failure modes — coordination breakdown, conformity cascades, goal-conflict escalation; informs parallelism.md (38K chars) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://www.anthropic.com/research/claude-code-expertise | Anthropic official (Jun 2026): ~400K Claude Code session analysis — human/Claude planning vs execution split; domain expertise predicts success (28K chars) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://code.claude.com/docs/en/whats-new | Weekly Claude Code feature digest (Week 13-37 2026) — complements /changelog — PROMOTED 2026-10-08 (fetched 200/rich) — STALE CONTENT 2026-11-30: newest entry still Week 37 (Sep 7-11), ~11 weeks behind the changelog; passes the size bar (14,925 chars) but do not use as a digest; raw CHANGELOG is the sole primary source | 2026-11-30 | active |
| https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents | Anthropic Engineering: initializer agent, progress files, one-feature-per-session for long-running agents (11K chars) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://code.claude.com/docs/en/hooks-guide | Official hooks how-to guide (companion to /hooks reference; ~60K chars) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-11-30 | active |
| https://claude.com/blog/steering-claude-code-skills-hooks-rules-subagents-and-more | Anthropic blog: CLAUDE.md vs rules vs skills vs hooks vs subagents by load timing, compaction persistence, context cost (17K chars) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://www.anthropic.com/research/building-effective-agents | Anthropic: foundational agent patterns — workflows vs agents, ACI design (25K chars; tooling section flagged dated by publisher) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://www.anthropic.com/engineering/writing-tools-for-agents | Anthropic Engineering: designing/evaluating tools for agents (15K chars) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md | SOLE PRIMARY source for release notes (scan last 90 days for new/changed/deprecated features); raw Claude Code changelog; fetch with curl to scratchpad and grep (WebFetch truncates /docs/en/changelog at 100k chars) — curl 200, 987162 bytes | 2026-11-30 | active |
| https://code.claude.com/docs/en/best-practices | Official Claude Code best practices — PROMOTED 2026-11-30 (fetched, 52345 chars text) | 2026-11-30 | active |
| https://code.claude.com/docs/en/permission-modes | Permission modes; auto mode now default — PROMOTED 2026-11-30 (fetched, 122594 chars text) | 2026-11-30 | active |
| https://code.claude.com/docs/en/costs | Official token-cost guidance incl. agent team costs — PROMOTED 2026-11-30 (fetched, 47313 chars text) | 2026-11-30 | active |
| https://code.claude.com/docs/en/cross-session-messaging | Cross-session messaging semantics; relevant to parallelism.md — PROMOTED 2026-11-30 (fetched, 37411 chars text) | 2026-11-30 | active |
| https://code.claude.com/docs/en/prompt-caching | Prompt-cache TTL buckets per request type — PROMOTED 2026-11-30 (fetched, 43180 chars text) | 2026-11-30 | active |
| https://code.claude.com/docs/en/workflows | Dynamic workflows doc — PROMOTED 2026-11-30 (fetched, 45722 chars text) | 2026-11-30 | active |
| https://www.anthropic.com/research/measuring-agent-autonomy | Anthropic official research on measuring AI agent autonomy in practice — PROMOTED 2026-11-30 (fetched, 38973 chars text) | 2026-11-30 | active |
| https://code.claude.com/docs/en/code-mode | Code Mode (2.1.323, experimental): REPL tool; hook/permission semantics under scripted tool calls — PROMOTED 2026-11-30 (Agent A curl .md 200, 33,130 chars) | 2026-11-30 | active |
| https://code.claude.com/docs/en/context-window | What loads when, what survives compaction (CLAUDE.md and unscoped rules re-injected; path-scoped rules summarized away) — PROMOTED 2026-11-30 (Agent A curl .md 200, 10,879 chars; used by Agent F) | 2026-11-30 | active |
| https://code.claude.com/docs/llms.txt | Full Claude Code docs index (232 pages); discovery source for new pages — PROMOTED 2026-11-30 (Agent A curl 200, 53,591 chars) | 2026-11-30 | active |
| https://www.anthropic.com/claude-fable-and-mythos-5-2 | Fable 5.2 / Mythos 5.2 launch post (Nov 9 2026): pricing, default effort, classifier-block rate, fallback models — PROMOTED 2026-11-30 (Agent A fetch 200, ~50K chars) | 2026-11-30 | active |
| https://www.anthropic.com/claude-sonnet-5-5 | Sonnet 5.5 launch post: CLI default effort, cache pricing, max-effort fan-out anecdote — PROMOTED 2026-11-30 (Agent A fetch 200, ~17K chars) | 2026-11-30 | active |
| https://www.anthropic.com/news/donating-agent-skills-to-the-agentic-ai-foundation | Agent Skills spec moved to the Agentic AI Foundation (Oct 22 2026); spec home agentskills.io — PROMOTED 2026-11-30 (Agent A fetch 200, ~2.0-2.5K chars body) | 2026-11-30 | active |

Fetch method: `curl -sL "<url>" -o "$SCRATCH/<file>"`, then `wc -c` for the thin-content bar and `grep -n` for the topic; use it for `code.claude.com/docs/en/<page>.md` and the raw changelog row above instead of WebFetch.

---

## Agent B — Model version and API surface

| URL                                                             | Purpose                            | Last Verified | Status |
| --------------------------------------------------------------- | ---------------------------------- | ------------- | ------ |
| https://code.claude.com/docs/en/model-config                    | Model aliases and effort levels    | 2026-11-30 | active |
| https://platform.claude.com/docs/en/models/overview | Current model IDs, pricing and deprecations — RETARGETED 2026-11-30 from /about-claude/models/overview (same-domain redirect; 19,617 chars, lists Fable 5.2). WARNING: served STALE (pre-Opus-5) content on 2026-07-24 despite 200/rich; cross-check against WebSearch on launch days | 2026-11-30 | active |
| https://platform.claude.com/docs/en/models/fable-5/overview | Fable 5 / Mythos 5 spec page (superseded as the `fable` target by Fable 5.2 on 2026-11-09) — RETARGETED 2026-11-30 from /about-claude/models/introducing-claude-fable-5-and-claude-mythos-5 (same-domain redirect; 8,426 chars) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5 | Official Opus 5 prompting guide: verbosity, over-verification removal, scope constraint, subagent spawn caps, thinking-disabled artifacts — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/about-claude/model-deprecations | deprecation/retirement status per model — defines the deprecated set for the fleet drift check (curl .md 200, 14238 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices | Tier 1 canonical prompting guide for all current models (66KB, fetched OK by Agent C) — PROMOTED 2026-11-30 (fetched, 82834 chars text) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/models/fable-5-2/overview | Fable 5.2 spec page: ID, context, pricing, retirement — PROMOTED 2026-11-30 (Agent B curl .md 200, 10,418 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/models/fable-5-2/whats-new-fable-5-2 | Fable 5.2 breaking changes, behavior differences, pricing — PROMOTED 2026-11-30 (Agent B curl .md 200, 28,328 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/models/fable-5-2/migration-guide | Fable 5.1 -> 5.2 migration guide (current most-recent migration guide) — PROMOTED 2026-11-30 (Agent B curl .md 200, 73,830 bytes; size/status checked, not read) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2 | Fable 5.2 prompting guide: effort, early stops, ownership sentence, subagent cost, caution pile-up (also Agent C) — PROMOTED 2026-11-30 (Agent B/C curl .md 200, 29,560 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-1 | Fable 5.1 prompting guide: lead keeps working, delivering work (also Agent C) — PROMOTED 2026-11-30 (Agent C curl .md 200, 55,853 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5 | Opus 5.5 prompting guide: effort calibration, unattended runs, untrusted-text marking (also Agent C) — PROMOTED 2026-11-30 (Agent B/C curl .md 200, 28,990 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-sonnet-5-5 | Sonnet 5.5 prompting guide: verification on coding tasks, initiative/scope (also Agent C) — PROMOTED 2026-11-30 (Agent C curl .md 200, 28,012 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-sonnet-5 | Sonnet 5 prompting guide: literal scope, code review harnesses (also Agent C) — PROMOTED 2026-11-30 (Agent C curl .md 200, 15,986 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-haiku-5-5 | Haiku 5.5 prompting guide: tell coding agents to verify (scorer/subagent prompts; also Agent C) — PROMOTED 2026-11-30 (Agent C curl .md 200, 16,655 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/effort | Effort parameter API reference (API vs Claude Code defaults) — PROMOTED 2026-11-30 (Agent B curl .md 200, 36,912 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/build-with-claude/effort-per-message | Per-message effort (beta) — PROMOTED 2026-11-30 (Agent B curl .md 200, 18,991 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/about-claude/models/model-ids-and-versions | Alias vs pinned-ID vs dateless-ID semantics — PROMOTED 2026-11-30 (Agent B curl .md 200, 5,684 bytes) | 2026-11-30 | active |
| https://platform.claude.com/docs/en/api/migration-2026-10-21 | API version 2026-10-21 migration (sampling params removed) — PROMOTED 2026-11-30 (Agent B curl .md 200, 78,752 bytes; read for deprecations cross-ref) | 2026-11-30 | active |

**Standing instruction:** if a model launch is suspected (announcement, user
mention, version bump elsewhere), cross-check the current-model list against
a fresh `WebSearch` — a 200/rich fetch from these docs pages can still be stale.

---

## Agent C — Prompt structure and instruction design

| URL                                | Purpose                                                                  | Last Verified | Status |
| ---------------------------------- | ------------------------------------------------------------------------ | ------------- | ------ |
| https://www.anthropic.com/research | Recent Anthropic papers on instruction-following and agent orchestration; page shows only Sep-Oct 2026 — see candidate sitemap.xml for dated listing — 2026-11-30: page showed only Sep 30-Nov 25 (24 of 213 posts); use sitemap.xml candidate for older posts | 2026-11-30 | active |
| https://arxiv.org/abs/2608.01326 | PREPRINT: Context Compaction Theory — formal analysis of selection vs summary compaction — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2607.05139 | PREPRINT: tests generated after faulty code catch 14% of faults vs 25% independent — bears on testing.md test-first — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2606.10209 | PREPRINT: Less Context, Better Agents — recent-tool-interaction retention + summaries beat full history — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/html/2603.20432v1 | PREPRINT: Coding Agents are Effective Long-Context Processors — file-system externalization, +17.3% over SOTA (full paper) — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2606.11213 | PREPRINT: Context Window Lifecycle — deterministic non-LLM eviction of finished action content — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2505.16944 | PREPRINT (NeurIPS 2025 spotlight): AGENTIF — 707 agentic instructions, constraint-count degradation benchmark — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2608.02645 | PREPRINT: postcondition checks + verify-before-retry + idempotency keys cut duplicate actions — retry-idempotency.md — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2605.17304 | PREPRINT: Context Codec/CCL — typed source-linked semantic units so commitments survive compression — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2510.22251 | PREPRINT: Prompting Inversion — constraint-heavy prompts help GPT-4o but hurt GPT-5 on GSM8K — PROMOTED 2026-10-08 (fetched 200/rich) | 2026-10-08 | active |
| https://arxiv.org/abs/2608.11727 | PREPRINT: Harness-IF — instruction following across the instruction surfaces of coding agents; all 12 models weaker on rules opposing default behavior — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2608.02639 | PREPRINT: Instruction Stacking Collapse — adherence drops sharply up to 20 stacked constraints; prompt "compiler" helps weak models only — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2604.15579 | PREPRINT: Symbolic Guardrails — ~75% of agent security/safety requirements enforceable by cheap symbolic checks outside the prompt — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2608.24641 | PREPRINT: Aging of Prompt Engineering Techniques — structured-prompting gains shrink on newer GPT models, persist on Qwen/Mistral — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2510.00615 | PREPRINT: ACON — failure-driven refinement of compression guidelines; 26-54% peak-token cut while preserving success — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2505.02709 | PREPRINT: Evaluating Goal Drift in LM Agents — drift under competing objectives grows with context length — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2608.05263 | PREPRINT: OrchestraBench — multi-agent failure modes (context pollution, premature action) and recoverability tiers — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2606.14831 | PREPRINT: constraint-evasive fabrication — agents facing contradictory rules invent obstacles; bears on diagnosis.md/autonomous restraint — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://research.google/blog/towards-a-science-of-scaling-agent-systems-when-and-why-agent-systems-work/ | Google Research (Tier 3): 180 agent configs — multi-agent helps parallelizable tasks, hurts sequential; informs parallelism.md — PROMOTED 2026-11-30 (fetched, 13145 chars text) | 2026-11-30 | active |
| https://www.martinfowler.com/articles/reduce-friction-ai | Martin Fowler/Thoughtworks (Mar 2026, Tier 3): five patterns for onboarding/design discussion/shared standards with AI assistants — PROMOTED 2026-11-30 (fetched, 15785 chars text) | 2026-11-30 | active |
| https://arxiv.org/abs/2607.19257 | PREPRINT: Prompt Design at Scale — instruction-count collapse (N=80), placement >= format effects, 64-128k context cliff; basis for P2/P5 [frontier-lag] — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://arxiv.org/abs/2605.10039 | PREPRINT: factorial study of coding agent config file structure (CLAUDE.md/AGENTS.md) vs instruction adherence — PROMOTED 2026-11-30 (abstract page 200, 1.3-1.9K chars abstract) | 2026-11-30 | active |
| https://www.anthropic.com/research/components-of-agent-memory | Anthropic research (2026-11-06): memory write/prune/structure evidence; wrong notes compound; bears on memory.md — PROMOTED 2026-11-30 (Agent C fetch OK) | 2026-11-30 | active |
| https://arxiv.org/abs/2610.30571 | PREPRINT: stale CLAUDE.md overrides code (86.4%); one-sentence precedence fix tested on Claude Code + Sonnet 5.5 — PROMOTED 2026-11-30 (Agent C abs + HTML read) | 2026-11-30 | active |
| https://arxiv.org/html/2611.13709v1 | PREPRINT: coding-agent adherence to context-file instructions is bimodal; per-category rates; enforcement recommendations — PROMOTED 2026-11-30 (Agent C HTML 178K chars, full read) | 2026-11-30 | active |
| https://devblogs.microsoft.com/dotnet/instructions-hygiene-what-frontier-models-still-need-you-to-say | Tier 3 practitioner: instruction-file keep/delete/phrase checklist (no experiments) — PROMOTED 2026-11-30 (Agent C fetch OK) | 2026-11-30 | active |

---

## Agent C — AI governance and risk frameworks

Widens Agent C's scope from "prompt structure" to "prompt structure +
governance" (AD-5) — a mild coherence stretch, flagged here rather than
spun into a fifth agent, which would break the four-agent parallel-launch
contract in `references/phase1-research-agents.md`.

**Cap: Agent C fetches at most 3 NIST URLs per run.** Phase 1 is a
barrier — all four research agents must finish before Phase 2 starts, so
an unbounded Agent C becomes the long pole for the whole run.

**Staleness threshold for this table: 180 days, not the registry's
generic 90-day decay** (AD-9). The AI RMF Playbook's forward states NIST
integrates comments on Playbook content on a semi-annual basis, so the
registry's default 90-day window would flag these URLs stale twice as
often as the publisher's own cadence.

| URL                                                        | Purpose                                          | Last Verified | Status |
| ----------------------------------------------------------- | ------------------------------------------------- | -------------- | ------ |
| https://airc.nist.gov/                                      | AIRC home                                          | 2026-10-08     | active |
| https://airc.nist.gov/airmf-resources/airmf/                | AI RMF Core (framework)                            | 2026-11-30 | active |
| https://airc.nist.gov/airmf-resources/playbook/              | AI RMF Playbook                                    | 2026-09-02     | active |
| https://airc.nist.gov/airmf-resources/playbook/audit-log/    | Playbook audit log (revision history)              | 2026-11-30 | active |
| https://airc.nist.gov/glossary/                              | Glossary                                           | 2026-08-09     | active |
| https://doi.org/10.6028/NIST.AI.100-1                        | AI RMF 1.0 document (DOI)                          | 2026-08-09     | active |
| https://doi.org/10.6028/NIST.AI.600-1                        | Generative AI Profile (NIST AI 600-1, companion)   | 2026-08-09     | active |
| https://airc.nist.gov/airmf-resources/crosswalks/            | Crosswalk Documents (AIRC)                         | 2026-08-09     | active |
| https://www.nist.gov/itl/ai-risk-management-framework | NIST ITL AI RMF page; where a revision announcement will appear (revision now tied to the White House AI Action Plan) — PROMOTED 2026-11-30 (Agent C fetch OK, ~8K chars) | 2026-11-30 | active |

---

## Candidate URLs (not yet promoted — promote to an active section after one fetch that passes the thin-content bar above; 200 status alone is not sufficient)

<!-- Code review (2026-09-20): drain rate raised to 20/run (was 10) per F165. An entry >270 days old and never promoted/cited is now marked "Demoted: expired (>270 days, never promoted)" instead of accumulating indefinitely — never deleted. Revisit the 20/run quota if the table keeps growing net of expiries. -->

| URL                                                                                       | Purpose                                                                                    | Suggested by    | Date Added |
| ----------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------ | --------------- | ---------- |
| https://modelcontextprotocol.io/docs                                                      | MCP protocol spec and server SDK docs                                                      | human           | 2026-06-05 |
| https://github.com/punkpeye/awesome-mcp-servers                                           | Community catalog of MCP servers by category                                               | human           | 2026-06-05 |
| https://semgrep.dev/docs                                                                  | Semgrep rule-based static analysis — offloads security pattern matching from LLM           | human           | 2026-06-05 |
| https://ast-grep.github.io/guide/introduction.html                                        | ast-grep structural search beyond current lsp.md coverage                                  | human           | 2026-06-05 |
| https://stryker-mutator.io/docs                                                           | Mutation testing (JS/TS/Python) — tells LLM which tests are structurally weak              | human           | 2026-06-05 |
| https://hypothesis.readthedocs.io/en/latest                                               | Property-based testing for Python — offloads edge-case discovery                           | human           | 2026-06-05 |
| https://fast-check.dev                                                                    | Property-based testing for JS/TS — offloads edge-case discovery                            | human           | 2026-06-05 |
| https://platform.claude.com/docs/en/docs/claude-code/tutorials                                  | Claude Code tutorials — unreachable 2026-06-09; replaced by code.claude.com/docs/en/tutorials (promoted 2026-06-10) | human           | 2026-06-05 |
| https://github.com/anthropics/claude-code                                                 | Official Claude Code GitHub repo — issues, discussions, example configs                    | Discovery agent | 2026-06-05 |
| https://registry.modelcontextprotocol.io/                                                 | Official MCP Registry for server discovery by category                                     | Discovery agent | 2026-06-05 |
| https://blog.modelcontextprotocol.io/posts/2025-11-25-first-mcp-anniversary/              | MCP 1-year anniversary: spec maturity, tool patterns, protocol evolution                   | Discovery agent | 2026-06-05 |
| https://smartscope.blog/en/generative-ai/claude/claude-code-best-practices-advanced-2026/ | Claude Code advanced best practices 2026: hooks, subagents, context management             | Discovery agent | 2026-06-05 |
| https://ofox.ai/blog/claude-code-hooks-subagents-skills-complete-guide-2026/              | Claude Code complete guide: hooks, subagents, skills configuration                         | Discovery agent | 2026-06-05 |
| https://beam.ai/agentic-insights/multi-agent-orchestration-patterns-production            | 6 multi-agent orchestration patterns for production systems                                | Discovery agent | 2026-06-05 |
| https://arxiv.org/abs/2512.12688                                                          | Theoretical foundations of prompt engineering — formal constraint specification (Dec 2025) | Discovery agent | 2026-06-05 |
| https://arxiv.org/abs/2509.17548                                                          | Prompts as software engineering artifacts — versioning, testing, maintenance               | Discovery agent | 2026-06-05 |
| https://arxiv.org/html/2501.15000v1                                                       | MDEval: evaluating and enhancing markdown awareness in LLMs — format effectiveness         | Discovery agent | 2026-06-05 |
| https://arxiv.org/html/2411.10541v1                                                       | Does prompt formatting impact LLM performance? Empirical study (Nov 2024)                  | Discovery agent | 2026-06-05 |
| https://arxiv.org/abs/2505.02133                                                          | Enhancing LLM code generation via multi-agent collaboration and runtime debugging          | Discovery agent | 2026-06-05 |
| https://arxiv.org/html/2508.00083v1                                                       | Survey: code generation with LLM-based agents — patterns and failure modes                 | Discovery agent | 2026-06-05 |
| https://arxiv.org/html/2601.00509                                                         | LLM-assisted secure code generation via RAG and multi-tool feedback                        | Discovery agent | 2026-06-05 |
| https://arxiv.org/pdf/2504.18985                                                          | Tracking LLM test generation maturity in industry — continuous evaluation                  | Discovery agent | 2026-06-05 |
| https://arxiv.org/html/2511.21382v1                                                       | LLMs for unit test generation: achievements, challenges, defect rates                      | Discovery agent | 2026-06-05 |
| https://arxiv.org/pdf/2604.03196                                                          | From claims to reality: code review agents in pull requests — empirical                    | Discovery agent | 2026-06-05 |
| https://arxiv.org/pdf/2509.21361                                                          | Maximum effective context window for real-world LLM applications (~20K tokens)             | Discovery agent | 2026-06-05 |
| https://arxiv.org/pdf/2604.08290                                                          | Tokalator: context engineering toolkit for AI coding assistants                            | Discovery agent | 2026-06-05 |
| https://arxiv.org/abs/2510.05748                                                          | Communication enables cooperation in LLM multi-agent systems                               | Discovery agent | 2026-06-05 |
| https://arxiv.org/pdf/2506.02943                                                          | Multi-agent LLMs for JUnit test generation — hallucination to consensus                    | Discovery agent | 2026-06-05 |
| https://arxiv.org/pdf/2603.15911                                                          | Human-AI synergy in agentic code review — collaboration patterns                           | Discovery agent | 2026-06-05 |
| https://www.anthropic.com/research/long-running-Claude                                    | Anthropic: CLAUDE.md special-file handling for long-running autonomous science agents      | Discovery agent | 2026-07-24 |
| https://martinfowler.com/articles/reliable-llm-bayer.html                                 | Martin Fowler/Thoughtworks (Jun 2026): context + harness engineering for production multi-agent reliability | Discovery agent | 2026-07-24 |
| https://blog.jetbrains.com/research/2025/12/efficient-context-management/                 | JetBrains research: observation masking beats LLM summarization for agent context management | Discovery agent | 2026-07-24 |
| https://semgrep.dev/blog/2026/comparing-open-source-ai-code-security-harnesses/            | Semgrep (Jul 2026): comparing LLM-led vs SAST-hybrid open-source AI security scanning approaches | Discovery agent | 2026-07-24 |
| https://zenity.io/blog/security/hard-boundaries-agentic-ai                                | Zenity: case for deterministic code-level "hard boundaries" over probabilistic guardrails in agentic AI | Discovery agent | 2026-07-24 |
| https://partnershiponai.org/wp-content/uploads/2025/09/agents-real-time-failure-detection.pdf | Partnership on AI (Sep 2025): framework for real-time AI agent failure detection           | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2601.20404                                                          | PREPRINT: AGENTS.md files cut agent runtime 28.6% and token use 16.6% without hurting task success | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2606.25257                                                          | PREPRINT: empirical study of how developers maintain/evolve agent context files (CLAUDE.md-style) | Discovery agent | 2026-07-24 |
| https://arxiv.org/html/2606.22528                                                         | PREPRINT: context compaction silently erases in-context safety constraints ("governance decay") | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2605.23574                                                          | PREPRINT: PushBench — agents complete plausible steps but fail to persist to verified completion | Discovery agent | 2026-07-24 |
| https://arxiv.org/html/2604.09443v3                                                       | PREPRINT: ManyIH — frontier models manage only ~40% accuracy resolving many-tier instruction hierarchies | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2507.13334                                                          | PREPRINT: survey systematizing context engineering (retrieval, processing, management) for LLMs | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2502.04295                                                          | PREPRINT: CFPO — joint content+format prompt optimization beats content-only optimization   | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2502.12197                                                          | PREPRINT: current techniques fall short of ensuring system prompt robustness under adversarial input | Discovery agent | 2026-07-24 |
| https://arxiv.org/html/2605.10481                                                         | PREPRINT: "constraint drift" in multi-agent systems — proposes signed, verifiable constraint state | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2510.18892                                                          | PREPRINT: 20-prompt framework testing instruction adherence across 256 LLMs, common failure modes | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2509.25370                                                          | PREPRINT: AgentDebug — root-cause isolation framework for cascading LLM agent failures      | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2601.06112                                                          | PREPRINT: ReliabilityBench — consistency/robustness/fault-tolerance benchmark; rate limiting most damaging fault | Discovery agent | 2026-07-24 |
| https://arxiv.org/html/2606.11672v1                                                       | PREPRINT: open-source LLM agents underperform Bandit SAST tool (recall <0.25, high false-positive) | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2508.14419                                                          | PREPRINT: iterative static-analysis feedback (Bandit/Pylint) cuts LLM code security issues 40%->13% | Discovery agent | 2026-07-24 |
| https://arxiv.org/abs/2607.01903                                                          | PREPRINT: HECATE — complexity metrics spanning prompt layer + code layer for LLM-integrated apps | Discovery agent | 2026-07-24 |
| https://arxiv.org/pdf/2607.25398 | (rel: 92) PREPRINT: HANDBOOK.md — benchmark for long-context agentic instruction following; no model exceeds 25% strict pass@1, directly tests CLAUDE.md-style files Demoted 2026-10-08: PDF body not extractable by fetch (binary stream, no readable text); retry via abs/HTML URL arxiv.org/abs/2607.25398 | Agent X | 2026-08-01 |
| https://dl.acm.org/doi/10.1145/3786304.3787891 | (rel: 88) Offscript (CHIIR 2026, peer-reviewed): agentic auditing methodology for instruction adherence to behavioral guidelines — Demoted 2026-09-02: fetch returned HTTP 403 Forbidden (paywall/access wall), no content retrievable | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2603.24755 | (rel: 87) PREPRINT: SlopCodeBench — benchmarks how coding agents degrade over long-horizon iterative tasks; directly relevant to autonomous-execution quality gates Demoted 2026-10-08: PDF body not extractable by fetch (binary stream, no readable text); retry via abs/HTML URL arxiv.org/abs/2603.24755 | Agent X | 2026-08-01 |
| https://dl.acm.org/doi/10.1145/3748302 | (rel: 84) ACM TOIS (peer-reviewed): survey on memory mechanisms of LLM-based agents — Demoted 2026-09-02: fetch returned HTTP 403 Forbidden (paywall/access wall), no content retrievable | Agent X | 2026-08-01 |
| https://dl.acm.org/doi/10.1145/3728894 | (rel: 84) ACM PACMSE (peer-reviewed): LLM hallucinations in practical code generation — phenomena, mechanism, mitigation — Demoted 2026-09-02: fetch returned HTTP 403 Forbidden (paywall/access wall), no content retrievable | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2604.03515 | (rel: 83) PREPRINT: Inside the Scaffold — source-code taxonomy of coding agent architectures (harness design patterns) | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2601.10343 | (rel: 83) PREPRINT: OctoBench — benchmarking scaffold-aware instruction following in repository-grounded agentic coding | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2603.06847 | (rel: 82) PREPRINT: Characterizing Faults in Agentic AI — taxonomy of failure types/symptoms/root causes; feeds diagnosis.md / error-handling.md | Agent X | 2026-08-01 |
| https://arxiv.org/html/2606.20683 | (rel: 81) PREPRINT: From Question Answering to Task Completion — survey on agent system and harness design | Agent X | 2026-08-01 |
| https://dl.acm.org/doi/abs/10.1145/3806007.3810961 | (rel: 80) ACM workshop (peer-reviewed): MCP-SecLint — open-source static analyzer for vulnerabilities in LLM tool integrations | Agent X | 2026-08-01 |
| https://ast-grep.github.io/advanced/prompting.html | (rel: 80) Official ast-grep docs: using ast-grep with AI tools/agents — extends existing lsp.md ast-grep coverage with agent-specific guidance | Agent X | 2026-08-01 |
| https://www.anthropic.com/research/prompt-injection-defenses | (rel: 79) Anthropic official research: mitigating prompt injection risk in browser/agent use | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2512.03549 | (rel: 78) PREPRINT: PARC — autonomous self-reflective coding agent for robust execution of long-horizon tasks | Agent X | 2026-08-01 |
| https://arxiv.org/abs/2601.19752 | (rel: 77) PREPRINT: Agentic Design Patterns — system-theoretic framework for engineering robust AI agents | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2607.01640 | (rel: 76) PREPRINT: AgentFlow — building agent dependency graphs for static analysis of agent programs | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2510.18893 | (rel: 76) PREPRINT: CodeCRDT — observation-driven coordination for multi-agent LLM code generation; relevant to parallelism.md | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2603.27277 | (rel: 75) PREPRINT: Codebase-Memory — tree-sitter-based knowledge graphs for LLM code exploration via MCP | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2603.29231 | (rel: 74) PREPRINT: Beyond pass@1 — reliability science framework for long-horizon LLM agents | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2606.19135 | (rel: 73) PREPRINT: A Technical Taxonomy of LLM Agent Communication Protocols | Agent X | 2026-08-01 |
| https://mlsec.org/docs/2026-icse.pdf | (rel: 73) ICSE 2026 (peer-reviewed): LLM-based vulnerability discovery through the lens of code metrics | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2606.22741 | (rel: 72) PREPRINT: GRADE — graph representation of LLM agent dependency and execution; dependency layer predicts agent failure | Agent X | 2026-08-01 |
| https://doi.org/10.1145/3696630.3728702 | (rel: 72) ACM FSE 2025 (peer-reviewed): From Prompts to Properties — rethinking LLM code generation with property-based testing | Agent X | 2026-08-01 |
| https://arxiv.org/abs/2506.18315 | (rel: 70) PREPRINT: using property-based testing to bridge LLM code generation and validation | Agent X | 2026-08-01 |
| https://www.anthropic.com/research/agentic-misalignment | (rel: 70) Anthropic official research: how LLM agents could become insider threats under autonomy | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2601.07190 | (rel: 70) PREPRINT: Active Context Compression — autonomous memory management in LLM agents (Focus agent, 22.7% token reduction) | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2607.00692 | (rel: 69) PREPRINT: Self-GC — self-governing context for long-horizon LLM agents | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2605.23135 | (rel: 68) PREPRINT: The Impact of AI Coding Assistants on Software Engineering — longitudinal study | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2607.05677 | (rel: 66) PREPRINT: From Conversation to Contribution — characterizing coding agents in open-source software | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2507.15003 | (rel: 65) PREPRINT: The Rise of AI Teammates in Software Engineering 3.0 | Agent X | 2026-08-01 |
| https://arxiv.org/pdf/2604.07192 | (rel: 80) PREPRINT: Compact Constraint Encoding for LLM Code Generation — compact/tag-based constraint headers cut prompt tokens 25-30% with no compliance loss; constraint type (counter-intuitive vs conventional) dominates compliance, not format | Agent X | 2026-09-02 |
| https://arxiv.org/abs/2601.13118 | (rel: 80) PREPRINT: 10 empirically-derived guidelines for prompting LLMs on code generation (I/O spec, pre/post-conditions, examples, ambiguity removal), validated against 50 practitioners | Agent X | 2026-09-02 |
| https://www.infoq.com/articles/agentic-fitness-functions-evolutionary-architecture/ | (rel: 80) InfoQ: LLM-judged "agentic fitness functions" as an advisory layer above deterministic fitness functions for architecture governance — extends architecture.md's fitness-function section | Agent X | 2026-09-02 |
| https://arxiv.org/html/2509.14404v1 | (rel: 79) PREPRINT: six-dimension taxonomy of prompt defects (specification, input, structure, context, performance, maintainability) — usable as an audit checklist for rules/skills | Agent X | 2026-09-02 |
| https://snorkel.ai/blog/coding-agents-dont-need-to-be-perfect-they-need-to-recover/ | (rel: 78) Snorkel AI: ~4,000 classified errors across 1,805 task runs, 8 frontier models incl. Claude — recovery rate (95% in passed vs 73.5% in failed tasks), not error frequency, separates task success from failure; bears on error-handling.md and diagnosis.md | Agent X | 2026-09-02 |
| https://arxiv.org/abs/2604.03135 | (rel: 76) PREPRINT: case study — LLM-generated ~16K lines of unit tests enabled safe legacy refactoring (78% branch coverage) but required correcting "weak value misalignment" in model output | Agent X | 2026-09-02 |
| https://github.com/ast-grep/agent-skill | (rel: 76) Official ast-grep Claude Code plugin/skill for AST-structural search — ready-made skill extending lsp.md's existing ast-grep coverage | Agent X | 2026-09-02 |
| https://arxiv.org/pdf/2601.11783 | (rel: 74) PREPRINT: "The Stability Trap" — LLM-as-judge auditing of instruction adherence produces inconsistent verdicts on identical tasks across repeated runs; any LLM-judge quality gate needs multi-run aggregation or a deterministic check | Agent X | 2026-09-02 |
| https://arxiv.org/abs/2605.17548 | (rel: 74) PREPRINT: five-stage "agentic code review" lifecycle (PR creation/augmentation/reviewer-selection/AI-review/retrospective) keeping humans at quality gates | Agent X | 2026-09-02 |
| https://arxiv.org/pdf/2604.17234 | (rel: 73) PREPRINT: task-aware MCP server recommendation — static "load every server" wastes context/latency; agents should get task-matched tool sets — bears on parallelism.md's >8-tool-per-agent limit | Agent X | 2026-09-02 |
| https://testdouble.com/insights/keep-your-coding-agent-on-task-with-mutation-testing | (rel: 72) Practitioner guide: wiring mutation testing into a coding agent's post-edit loop catches tests that pass against deliberately broken code, beyond coverage metrics — actionable for testing.md | Agent X | 2026-09-02 |
| https://arxiv.org/abs/2410.04596 | (rel: 70) CHI 2025 author preprint (canonical ACM DOI 403'd): design considerations for proactive vs reactive AI programming assistants — when a shared-workspace assistant should offer unprompted suggestions; bears on autonomous-execution.md's push-forward-vs-stop judgment calls | Agent X | 2026-09-02 |
| https://arxiv.org/pdf/2510.09907 | (rel: 70) PREPRINT: agentic property-based testing finds real bugs across the Python package ecosystem at scale — extends testability.md's PBT guidance with an empirical result | Agent X | 2026-09-02 |
| https://arxiv.org/abs/2511.21788 | (rel: 68) PREPRINT: cross-language LLM refactoring evaluation — Java reaches 99.99% correctness at 10-shot; few-shot count materially affects refactoring reliability | Agent X | 2026-09-02 |
| https://platform.claude.com/docs/en/models/fable-5-1/overview | Fable 5.1 model page — specs, pricing, retirement date (referenced from models/overview; not yet fetched) | Agent B | 2026-09-02 |
| https://platform.claude.com/docs/en/models/fable-5-1/whats-new-fable-5-1 | Fable 5.1 changelog vs Fable 5 — feeds next run's New-capabilities section | Agent B | 2026-09-02 |
| https://platform.claude.com/docs/en/build-with-claude/context-windows | Context-window sizing/tokenizer reference cited by the [1m] doc rows | Agent B | 2026-09-02 |
| https://www.anthropic.com/news/redeploying-fable-5 | Anthropic statement on the Fable 5 access-restoration incident | Agent B | 2026-09-02 |
| https://docs.aws.amazon.com/bedrock/latest/userguide/model-card-anthropic-claude-fable-5-1.html | AWS Bedrock model card for Fable 5.1 — independent launch-date corroboration | Agent B | 2026-09-02 |
| https://arxiv.org/pdf/2606.20683 | PREPRINT: survey of agent system and harness design; PDF truncated this run, re-fetch HTML | Agent C | 2026-09-02 |
| https://www.anthropic.com/research/teaching-claude-why | Anthropic research (2026-05-08): reducing agentic misalignment | Agent C | 2026-09-02 |
| https://code.claude.com/docs/en/whats-new/2026-w37 | Per-week Claude Code digests (Week 37 newest verified). 2026-10-09 curl: w38/w39/w40/w41 all 404 (page and .md); next check w38 | Agent A | 2026-10-08 |
| https://arxiv.org/abs/2603.24755 | PREPRINT: SlopCodeBench abs page (curl 200, 45786 bytes); replaces unreadable PDF row | Agent X | 2026-10-09 |
| https://www.anthropic.com/sitemap.xml | dated listing of research/blog posts (curl 200, 71013 bytes, 523 lastmod entries, newest 2026-10-09); llms.txt is 404 | Agent X | 2026-10-09 |
| https://code.claude.com/docs/en/plugins/mods/overview | Claude Mods (2.1.287) plugin hooks and $.ui API | Agent A | 2026-10-08 |
| https://www.anthropic.com/claude-haiku-5-5 | Haiku 5.5 launch post (Oct 7 2026; fetched rich by Agent A) | Agent A | 2026-10-08 |
| https://www.anthropic.com/claude-opus-5-5 | Opus 5.5 launch post (fetched rich by Agent A) | Agent A | 2026-10-08 |
| https://platform.claude.com/docs/en/models/opus-5-5/overview | Opus 5.5 spec page | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/models/opus-5-5/migration-guide | Opus 5.5 migration checklist from Opus 5 / Sonnet 5; fetched 200/rich by Agent B | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/models/haiku-5-5/overview | Haiku 5.5 spec page; fetched 200/rich by Agent B | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/models/haiku-5-5/whats-new-haiku-5-5 | Haiku 5.5 changes vs 4.5 | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/models/haiku-5-5/migration-guide | Haiku 5.5 migration guide | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/models/sonnet-5-5/overview | Sonnet 5.5 spec page; fetched 200/rich by Agent B | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/models/sonnet-5-5/whats-new-sonnet-5-5 | Sonnet 5.5 breaking changes (between_tools, forced tool use, thinking-block binding) | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/build-with-claude/task-budgets | Task budgets (beta) for agentic workloads | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/about-claude/pricing | Full pricing incl. cache writes and long-context steps | Agent B | 2026-10-08 |
| https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-4-8 | Older-generation Opus 4.8 guide; low priority | Agent C | 2026-10-08 |
| https://aclanthology.org/2026.acl-long.820/ | AdvancedIF (ACL 2026): system-level/multi-turn instruction rubrics; not fetched | Agent C | 2026-10-08 |
| https://arxiv.org/abs/2606.15376 | PREPRINT: CoAgent concurrency control for multi-agent coding; only seen via blog, verify | Agent C | 2026-10-08 |
| https://arxiv.org/abs/2607.25398 | PREPRINT: HANDBOOK.md abs page (fetched OK); replaces unreadable PDF URL in Agent X row | Agent C | 2026-10-08 |
| https://arxiv.org/abs/2602.11988 | (rel: 92) PREPRINT: Evaluating AGENTS.md — LLM-generated repo context files tend to lower agent success and raise cost; directly tests CLAUDE.md-style files | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2607.09510 | (rel: 88) PREPRINT: Failure as a Process — 1,794 CLI coding-agent trajectories; recovery (71% of successes recover) not error-free runs separates success; bears on diagnosis.md/error-handling.md | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2603.03456 | (rel: 85) PREPRINT: Asymmetric Goal Drift in Coding Agents Under Value Conflict — agents drift from AGENTS.md constraints under competing pressure; bears on rules enforcement | Agent X | 2026-11-30 |
| https://www.anthropic.com/research/multi-agent-research-system | (rel: 85) Anthropic Engineering (Tier 1): how Anthropic built its multi-agent research system — delegation prompts, effort scaling, subagent lessons; informs parallelism.md | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2601.13295 | (rel: 86) PREPRINT: CooperBench — paired coding agents ~30% less successful than solo; coordination/communication failures; bears on parallelism.md | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2611.10058 | (rel: 84) PREPRINT: From Delegation to Action Approval — survey of 203 developers on autonomy/approval practices with coding agents; bears on permission rules and autonomous-execution.md | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2610.02163 | (rel: 82) PREPRINT: AutoCompact — when a coding agent should trigger compaction; bears on compaction guidance | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2606.13449 | (rel: 82) PREPRINT: Toward Instructions-as-Code — impact of CLAUDE.md/AGENTS.md instruction files on agentic pull-request complexity | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2606.05391 | (rel: 80) PREPRINT: Human oversight of agentic systems in practice — developers' oversight work and heuristics; bears on human-in-the-loop gates | Agent X | 2026-11-30 |
| https://arxiv.org/abs/2605.22175 | (rel: 78) PREPRINT: SWE-Mutation — LLM-written test suites scored against mutated fooling patches; bears on testing.md assertion quality | Agent X | 2026-11-30 |
| https://code.claude.com/docs/en/commands | Built-in commands + bundled skills list; detects user-skill name shadowing (e.g. /code-review); not fetched | Agent A | 2026-11-30 |
| https://code.claude.com/docs/en/env-vars | Env var reference (CLAUDE_CODE_SUBAGENT_EFFORT, retry watchdog, idle compaction, progress summaries); not fetched | Agent A | 2026-11-30 |
| https://agentskills.io | Agent Skills open spec home (versioned releases planned); not fetched | Agent A | 2026-11-30 |
| https://claude.com/blog/claude-model-and-effort-level-in-claude-code | Anthropic blog linked from model-config: choosing model and effort in Claude Code; not fetched | Agent B | 2026-11-30 |

---

## Discovery Queries

Organized by theme. The discovery agent runs all of these each pass via
WebSearch, evaluates results against `research-sources.md` tier criteria,
fetches the top candidates to assess content quality, and adds qualifying
new entries to **Candidate URLs** above. Queries are maintained here so they
are versioned and curated independently of the skill logic.

A query ending in ` @domains: a.com,b.com` is domain-restricted: Agent X passes those domains as WebSearch `allowed_domains` and strips the suffix from the query text (WebSearch ignores search-engine operators).

Speed is not a criterion for self-improve runs. Breadth is. Add queries
freely; remove only if a theme is fully saturated in the active URL list.

### Claude Code and Anthropic

- `"Claude Code" new features 2025 2026`
- `Claude Code documentation @domains: platform.claude.com`
- `agent instruction-following research @domains: anthropic.com`
- `"Claude Code" hooks settings agents best practices`
- `Anthropic model capabilities limitations coding 2026`

### Agentic coding and AI-assisted development

- `agentic coding patterns best practices 2025 2026`
- `AI coding assistant workflow integration research`
- `LLM code generation quality techniques research`
- `AI pair programming patterns developer experience`
- `autonomous coding agent design research`

### Context management

- `LLM context window management strategies research`
- `long context LLM agent techniques 2025`
- `conversation context preservation LLM`
- `"context window" coding assistant optimization`
- `LLM working memory agent architecture research`

### Staying on task and instruction following

- `LLM instruction following research 2025 2026`
- `agent task completion multi-step execution research`
- `LLM task drift focus system prompt research`
- `"instruction following" system prompt structure effectiveness`
- `LLM goal persistence agent research`

### Compaction and summarization

- `LLM context compaction summarization agent research`
- `conversation summarization LLM memory research`
- `LLM memory hierarchies agent architecture`
- `"context compression" LLM agent research 2025`

### Expressing constraints

- `LLM constraint specification prompt engineering research`
- `system prompt guardrails constraint satisfaction research`
- `instruction adherence LLM agent study`
- `"constraint keywords" LLM prompt effectiveness`
- `hard vs soft constraints LLM agent behavior`

### Human-AI collaboration

- `human-AI collaboration software development research`
- `developer AI workflow integration best practices 2025`
- `interactive programming AI assistant research`
- `human in the loop agent design research`
- `"co-pilot" programming patterns effectiveness`

### Multi-agent orchestration

- `multi-agent orchestration patterns research 2025`
- `LLM agent coordination communication research`
- `"agentic systems" design patterns evaluation`
- `parallel agent execution coordination research`
- `multi-agent task decomposition research`

### Prompt engineering and system prompt design

- `prompt engineering research arxiv 2025 2026`
- `system prompt structure LLM effectiveness research`
- `"chain of thought" agent reasoning prompt research`
- `LLM prompt design principles empirical research`
- `instruction format markdown LLM response quality`

### Reliability and error handling

- `LLM agent reliability robustness research`
- `error recovery agentic systems research`
- `LLM hallucination mitigation coding context`
- `agent failure modes detection recovery research`

### Code quality and testing with LLMs

- `LLM test generation quality research`
- `AI code review effectiveness research`
- `LLM refactoring code quality research 2025`
- `test-driven development AI assistant research`

### Tool-augmented LLMs — offloading to specialized tools

The key question per query: what tasks are LLMs structurally bad at that a
deterministic or specialized tool does reliably? Look for accuracy improvement
evidence, not just integration tutorials.

**Research and paradigms:**
- `"tool augmented" LLM code generation accuracy research 2025 2026`
- `"tool use" LLM agent developer tools coding accuracy improvement`
- `LLM specialized tool integration research ReAct coding`
- `"function calling" LLM code analysis accuracy research`
- `tool-calling LLM agent correctness improvement empirical`

**MCP ecosystem — practical catalog:**
- `"model context protocol" MCP server tools catalog 2025`
- `awesome MCP servers developer tools list`
- `awesome-mcp mcp-servers list @domains: github.com`
- `MCP server static analysis linting code intelligence`
- `"modelcontextprotocol" developer tools integration`

**Static analysis and security offloading:**
- `semgrep LLM code review integration accuracy`
- `"static analysis" LLM agent integration developer tools`
- `AST tree-sitter LLM code understanding accuracy`
- `"language server protocol" LLM agent integration accuracy`
- `ShellCheck bandit trivy LLM security agent integration`

**Code intelligence beyond LSP:**
- `code search semantic LLM agent accuracy tools`
- `symbol indexing LLM agent ctags universal-ctags`
- `"code intelligence" tools LLM developer agent 2025`
- `ripgrep ast-grep LLM agent structural search tools`

**Test quality and coverage offloading:**
- `mutation testing LLM agent code quality stryker mutmut`
- `"property based testing" LLM agent code generation`
- `code coverage analysis LLM integration accuracy`
- `"test quality" automated tools LLM agent integration`

**Dependency, vulnerability, and schema tools:**
- `dependency analysis tools LLM agent accuracy`
- `SBOM vulnerability scanning LLM agent integration`
- `OpenAPI schema validation LLM agent accuracy`
- `"json schema" validator LLM agent contract testing`
- `secret detection gitleaks LLM agent security`

**Architecture and complexity tools:**
- `cyclomatic complexity tools LLM agent code review`
- `dependency graph visualization LLM coding agent`
- `"code metrics" automated tools LLM agent integration`
- `architecture fitness functions automated LLM agent`

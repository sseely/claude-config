# Self-Improve Phase 1 — Agent A (Claude Code ecosystem) — 2026-11-30

Scope: changelog delta 2.1.296 (Oct 9) -> 2.1.333 (Nov 30), from the raw
CHANGELOG.md (curl). Added/Removed/Deprecated/Updated/Reverted lines read in
full (244 lines); Changed/Improved lines keyword-filtered (hooks, skills,
subagents, memory, effort, compaction, MCP, permissions; mod/gateway/VS
Code/Desktop/self-hosted lines dropped); Fixed lines skipped. Doc pages
fetched with curl and grepped by topic, not read end to end. Blog: 3 posts
read fully (Fable/Mythos 5.2, Sonnet 5.5, Agent Skills donation). Haiku 5.5
and Opus 5.5 posts were covered on 2026-10-08 and not re-read.

Prior-run findings now resolved in config (not re-reported): Haiku 5.5 alias
in model-routing.md, `onFailure: "block"` on guard-bash, StopFailure wired,
`permissions.defaultMode: auto`, `fallbackModel`, `syncClaudeAiSkills/Plugins:
false`, agent-team wording in CLAUDE.md, `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS`
in parallelism.md, `/doctor prompt-audit` + `/skill-doctor` in Phase 2.

Grep scope for "config grep" below: `~/.claude` excluding .agent-notes,
projects, agents-archive, plugins, caches, logs, history, research-urls.md,
code-review-tasks.md.

## New Features Unused

- **Warning** — User skill `code-review` shadows the bundled `/code-review`.
  Evidence: skills doc "Same name in ... a bundled skill -> Your skill, unless
  Claude Code reserves the name"; the session skill listing shows only the
  user description. The bundled skill gained in this window: REVIEW.md support
  (2.1.333), whole-branch review against the default branch with no target
  (2.1.329), bugs + CLAUDE.md violations only with Important/Pre-existing/Nit
  marks and a suggested fix per finding (2.1.328), effort-first guidance
  (2.1.311); `/simplify` now owns cleanups (2.1.328). Sonnet 5.5 launch post:
  at Max effort Sonnet ran the code-review skill more often, splitting reviews
  across subagents, which caused timeouts and out-of-scope edits in two eval
  cases. Config grep: `skills/code-review/SKILL.md` (12-dimension parallel
  review) is called by `skills/review-pr` and `skills/issue-queue` (`claude
  -p` runs `/code-review`). Recommendation: decide deliberately. Either rename
  the custom skill (e.g. `deep-review`) and update review-pr/issue-queue
  callers so the bundled `/code-review` and `/simplify` are reachable, or keep
  the shadow and record why in the skill. Benchmark one PR both ways for cost
  and findings first. Confidence: HIGH on the shadowing, MEDIUM on which is
  better.
- **Suggestion** — `CLAUDE_CODE_SUBAGENT_EFFORT` (2.1.316) and the subagent
  effort precedence (2.1.317). Evidence: sub-agents doc "When a subagent has
  no effort field or parameter": `CLAUDE_CODE_EFFORT_LEVEL` > spawning
  subagent's / skill's turn effort > `CLAUDE_CODE_SUBAGENT_EFFORT` > session
  level, and the session level does not apply to subagents on another model
  (they use that model's saved level or its default). settings.json sets
  `effortLevel: high` + `modelSettings.claude-opus-5-5.effortLevel: high`, so
  the 34 `model: sonnet` agents run at Sonnet's default (medium) unless they
  set `effort:` (only 5 agents do). Config grep `CLAUDE_CODE_SUBAGENT_EFFORT`
  = 0. Recommendation: add the precedence chain and the env var to the Effort
  note in `rules/model-routing.md` (one line); choose either
  `CLAUDE_CODE_SUBAGENT_EFFORT` or `modelSettings.claude-sonnet-5-5` to make
  the subagent default explicit. Confidence HIGH.
- **Suggestion** — `permissions.blockWritesOutsideWorkingDirectories`
  (2.1.314): Write/Edit/NotebookEdit refuse paths outside working dirs in every
  mode, including bypass; scope "Any file", so a project can turn it on.
  Config grep = 0. Fits the autonomous template (`hooks/autonomous-toggle.sh`
  copies `templates/autonomous-settings.json` into the project's
  `.claude/settings.json`) and the sandbox skill. Caveat from the docs: it
  also removes EnterWorktree/ExitWorktree. Recommendation: add to the
  autonomous template only. Confidence HIGH on the feature, MEDIUM on fit.
- **Note** — `permissions.denyInsteadOfPrompting` (2.1.319) is User/managed/
  `--settings` scope only ("A repository can't set it for you"), so the
  autonomous template (copied to project settings) cannot use it. The
  issue-queue driver already passes `--permission-prompts none`
  (`skills/issue-queue/scripts/lib/session.sh:186`), the per-run equivalent.
  Recommendation: none, unless an unattended path that does not pass that flag
  appears; then pass a `--settings` file. Confidence HIGH.
- **Note** — Code Mode (2.1.323, experimental, opt-in via
  `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1`; ignored in project settings). Claude
  writes JavaScript that calls tools through a `REPL` tool. Hook implications
  from the code-mode doc: a PreToolUse hook that errors no longer refuses the
  call unless `onFailure: "block"` (guard-bash has it); UserPromptSubmit hooks
  no longer see script output (2.1.328); Bash-guard hooks should check each
  part of a compound command; subagents with a `tools:` list need `REPL`
  added. Config grep = 0. Recommendation: do not enable yet; if piloted, test
  guard-bash.py and check-complexity.py under it first. Confidence HIGH.
- **Note** — Subagent frontmatter `autoCompactWindow` (2.1.296; lowers the
  window since 2.1.312, never raises it). Config grep = 0. Useful only for
  long-running agents; no action now. Confidence HIGH.
- **Note** — Bundled `/run` and `/verify` skills exist (skills doc; this
  session's skill list includes `run`). Config has no `verify` skill. Prior
  note stands: no action unless verify-before-commit is wanted. Confidence
  HIGH.

## Hook Opportunities

- **Suggestion** — New event `PreSkillShellCommand` (2.1.332): can refuse a
  skill or command's inline `!` shell commands as it loads; supports `if`.
  Earlier versions open a dialog at start if a settings file names it.
  Config grep = 0; no user skill uses inline `!` injection (grep of
  skills/*/SKILL.md), but plugin and MCP skills (now beta, 2.1.332) can.
  Recommendation: low priority; if added, route it through guard-bash.py's
  deny logic so skill-injected commands get the same guard as Bash calls.
  Confidence MEDIUM.
- **Note** — Hook semantics changed in this window. Config impact checked:
  - 2.1.326: `"decision": "block"` holds in more cases. check-complexity.py:89
    and check-frontmatter.py:84 emit it only on real violations, so no change.
  - 2.1.300: PreToolUse/PermissionRequest `updatedInput` validated; unknown
    keys dropped. No hook in config emits `updatedInput`.
  - 2.1.319: PostToolUse hooks now run (10 s cap) on calls that finish after
    an interrupt; check-complexity/frontmatter must tolerate that (they are
    stateless per call).
  - 2.1.323: a permission-check error after a PreToolUse "allow" now decides
    as if no hook answered. guard-bash returns `ask`, not `allow`.
  - 2.1.330: prompt hooks accept `haiku`/`sonnet` aliases in `model`.
  - 2.1.331: PermissionDenied `retry: true` means "retry only if you asked".
  - 2.1.314: hook `if` such as `Monitor(tail *)` matches Monitor commands.
  Confidence HIGH.
- **Note** — iTerm2 `it2 handle-agent-hook` runs synchronously on
  PreToolUse, PostToolUse, PermissionRequest, Stop, SubagentStop,
  UserPromptSubmit, SessionStart, SessionEnd, StopFailure and Notification,
  which is two process spawns per tool call. 2.1.333 notes improved input
  responsiveness "with many hooks configured", which points at this cost.
  Recommendation: if it2 only reports status (no decision JSON), mark the
  PreToolUse/PostToolUse entries `"async": true`; leave PermissionRequest
  sync. Verify it2's output contract first. Confidence LOW (it2 behavior not
  checked).
- **Note** — `/status` now lists broken agent/skill/command files, ignored
  permission settings and hook matchers that never match (2.1.327). Phase 2
  runs `/doctor prompt-audit`, `/skill-doctor` and `/usage` but not `/status`
  (phase2-audit-agents.md:17-18). Recommendation: add `claude -p "/status"` to
  that Phase 2 step. Confidence MEDIUM (`/status` output under `-p` not
  verified).

## Model Routing Improvements

- **Warning** — `fable` now resolves to Claude Fable 5.2 (`claude-fable-5-2`,
  2.1.321, Nov 9). `rules/model-routing.md:12` still says
  `fable`=`claude-fable-5-1` (v2.1.257+). model-config doc: "the `fable` alias
  resolves to ... Fable 5.2 everywhere else" (not gateway); saved
  `claude-fable-5-1` user picks migrate to `fable`. Launch post: $8/$40 per
  Mtok, $0.20 cache reads, 1M context (changelog), default effort Medium in
  Claude Code, about 55% fewer safety-classifier blocks than 5.1, fallback to
  Opus 4.8 (cyber) / Opus 5 (bio), Opus 5.5 named the "daily driver" with
  Fable for the most ambitious open-ended work. Same stale ID in
  `skills/self-improve/references/phase1-research-agents.md:82` (Agent B
  table). Recommendation: update the alias line to `claude-fable-5-2`
  (v2.1.321+). Fable defaults to Medium, so the table's `high`/`xhigh` for
  Fable needs `modelSettings.claude-fable-5-2.effortLevel` or `--effort` to
  take effect. Confidence HIGH.
- **Suggestion** — Sonnet 5.5 launch post facts not in config: default effort
  Medium in Claude Code (High on the Platform); cache reads $0.10 (confirmed
  by changelog 2.1.296, which resolves the prior run's UNKNOWN); "needs less
  prescriptive prompting"; Max effort raised subagent fan-out and
  out-of-scope edits. Recommendation: add an anti-pattern row to
  model-routing.md: "Sonnet at `max` for scoped edits -> more subagent
  fan-out and scope drift; use `high`/`xhigh`". Confidence MEDIUM (based on
  one eval anecdote in the post).
- **Note** — `ultrathink` runs the turn at xhigh on the 5.5 models and Fable
  5.1 (2.1.311); `CLAUDE_CODE_DISABLE_ULTRATHINK` (2.1.316). The
  extended-thinking rule talks about `effort:`/`/effort` only. Optional
  one-line mention. Confidence HIGH.
- **Note** — Opus 4.8 fast mode is removed today (2026-11-30, deprecated in
  2.1.316). Config grep for Opus 4.8 / fast mode = 0. No action. Confidence
  HIGH.
- **Note** — 2.1.330: a skill's `model:` (other than `context: fork`) no
  longer moves subagents, forks or compaction off the session model. 2.1.326:
  plan-mode auto-compaction uses the answering model (Opus under `opusplan`),
  so it costs more. One agent uses `opusplan`. Confidence HIGH.

## MCP Opportunities

- **Suggestion** — Skills from MCP servers (beta, 2.1.332; shown as
  `server:skill`; `Skill(mcp__<server>__*)` allow rules work only in user or
  managed settings). MCP tasks (2.1.319): long MCP calls move to the
  background automatically; `CLAUDE_CODE_DISABLE_MCP_TASK_BACKGROUND` opts
  out. Config grep = 0. No current server (serena, forge, github) is known to
  ship skills. Recommendation: none now. Revisit if forge's MCP server
  publishes skills, since it could replace parts of `skills/forge-app`.
  Confidence MEDIUM.
- **Note** — Breaking-ish MCP changes to verify with `/mcp` after upgrade:
  the v1 MCP client is removed and `MCP_SDK_GENERATION=v1` is now a compat
  mode for the v2 client (2.1.323); MCP allow rules and agent `tools:` lists
  match only the exact server name (2.1.299), and a server whose name
  contains `__` must be written `mcp__<whole name>__*`; `.mcp.json` approvals
  match the exact name (2.1.323). Config: `mcp__serena__*` in settings and
  `mcp__forge__*` tool names in forge-app-developer are exact, so no change.
  Confidence HIGH.
- **Note** — MCP tool description cap raised 2,048 -> 4,096 chars (2.1.296);
  `claude mcp add-json <name> -` reads JSON from stdin so tokens stay off the
  command line (2.1.327), which is relevant to the sandbox skill's secret
  handling. Confidence HIGH.

## Memory System Insights

- **Suggestion** — Idle compaction (2.1.299, terminal): a conversation of
  200K+ tokens left idle about 54 minutes is compacted before the 1-hour
  prompt cache expires. Settings: `idleCompaction: false`,
  `CLAUDE_CODE_IDLE_COMPACT_MIN_TOKENS`. This fires PreCompact/PostCompact
  and the SessionStart `compact` matcher (re-injects
  post-compact-context.md) without user action. Config grep = 0. The
  default-on behavior suits the cost goals. Recommendation: no setting change;
  add one line to `rules/memory.md` or post-compact-context.md saying idle
  compaction is a normal source of compaction during long autonomous waits.
  Confidence HIGH.
- **Note** — Compaction changes: the skill list is re-sent after compaction
  and `/reload-skills` sends only deltas (2.1.304); uploaded files, downloads
  and saved tool results are no longer re-attached (2.1.333); tool names from
  before compaction are kept in the summary (2.1.304). Skills that rely on a
  saved tool-result file surviving compaction must re-read it.
  Confidence HIGH.
- **Note** — On-demand CLAUDE.md and path-scoped rules have had a size limit
  since v2.1.309 (150,000 chars on 1M-context 5.x models). All config files
  are far below it. No action. Confidence HIGH.

## Agent Design Patterns

- **Suggestion** — Subagent lifecycle additions relevant to
  `rules/parallelism.md` "Resume, do not re-spawn": `/tasks` has an "Earlier
  in this session" row listing finished subagents, which can be reopened and
  messaged even after a restart (2.1.319); SendMessage to a running
  background agent arrives earlier (2.1.317); after compaction, Claude is
  told to `SendMessage` a completed subagent whose output file is unreadable
  (2.1.327); a subagent resumed by a sibling's message follows session
  permissions (2.1.327); subagents with no model keep their start model on
  resume, even after `/model` (2.1.327); after a safeguard stop, Claude
  retries narrower or reports instead of doing the work itself (2.1.319,
  2.1.323). Config: parallelism.md already says to resume via SendMessage.
  Recommendation: no rule change needed; optional one-line pointer to
  `/tasks` -> Earlier in this session. Confidence HIGH.
- **Note** — `subagentStatusLine` setting removed (2.1.323). Config grep = 0;
  nothing stale. A plugin's `agent` setting is deprecated (2.1.323); no
  plugins authored here. Confidence HIGH.
- **Note** — Worktree-isolated subagents now refuse git commands that can
  rewrite shared branches, `git bisect run` and `git maintenance` (2.1.325,
  2.1.326); ExitWorktree asks before removing a worktree that may hold
  unsaved work and refuses while a background job runs in it (2.1.326-327).
  The prior suggestion to add `isolation: worktree` to write-heavy agents
  (still 0 agents) is safer now. Confidence MEDIUM.
- **Note** — Agent Skills spec donated to the Agentic AI Foundation (Linux
  Foundation), Oct 22. Spec home is agentskills.io; the roadmap lists
  versioned releases and security guidance for skill authors. No SKILL.md
  format change announced. Recommendation: watch for a versioned spec; the
  frontmatter check in check-frontmatter.py may need to follow it.
  Confidence HIGH on the facts, LOW on impact.

## Cost Optimization

- **Suggestion** — `CLAUDE_CODE_DISABLE_AGENT_PROGRESS_SUMMARIES=1` (2.1.323,
  available since 2.1.318) turns off subagent progress summaries and the
  requests that write them. 2.1.328 moved them to the small fast model on the
  Anthropic API ("far fewer tokens"), so the saving is now small.
  Recommendation: set it only in `templates/autonomous-settings.json` env
  (no one watches progress there). Confidence MEDIUM.
- **Suggestion** — `/usage` now warns about max effort, workflows, always-on
  context and large tool results (2.1.299). OTel `api_request` splits cache
  writes into 5m/1h (2.1.300), which can measure the cost of
  `subagentPromptCacheTtl: "1h"`. Recommendation: Phase 2's `/usage` step
  should capture the new warnings. Confidence MEDIUM.
- **Note** — Retry tuning for unattended runs:
  `CLAUDE_CODE_OVERLOADED_RETRY_MAX_DELAY_MS` (2.1.296),
  `CLAUDE_CODE_RETRY_WATCHDOG_MAX_USAGE_LIMIT_WAIT_MS` (2.1.301),
  `CLAUDE_CODE_RETRY_WATCHDOG_USAGE_LIMIT_RECHECK_MS` (2.1.305). The template
  sets `CLAUDE_CODE_RETRY_WATCHDOG` + `_MAX_WAIT_MS` only. Recommendation:
  add `_MAX_USAGE_LIMIT_WAIT_MS` so an overnight run ends rather than waiting
  days for a weekly reset. Confidence MEDIUM.
- **Note** — Read tool `allow_large` (2.1.296), and the Read "file unchanged"
  stub was removed (2.1.317), so re-reads now cost full tokens. The
  rule-level guidance to pass line ranges (prompting-quality.md) matters more.
  Confidence HIGH.

## Carried Forward (prior findings still absent from config)

- `omitClaudeMd: true` on mechanical read-only agents: grep = 0 (prior
  Suggestion, MEDIUM).
- `maxTurns` on scoring/research agents: 0 agents (only the frontmatter
  test fixture).
- Hook handler `if` to narrow check-complexity.py / check-frontmatter.py
  spawns: `"if"` grep = 0.
- `PreModelSwitch` hook (log-only, for Fable/Opus reroutes): grep = 0.
- `experimental.cacheTtl` per-agent override: grep = 0.

## Fetch Log

All fetch-guard checks passed: every URL returned 200, stayed on its
expected domain, and had at least 1000 chars. Staleness blind spot:
whats-new is current only through Week 37 (Sep 7-11), so it adds nothing for
this window (Warning below).

| URL | chars | status | read depth |
|---|---|---|---|
| https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md | 1,459,004 | 200 | delta 2.1.296-2.1.333 (483,637 chars): Added/Removed/Deprecated/Updated full; Changed/Improved filtered; Fixed skipped |
| https://code.claude.com/docs/en/changelog.md | 1,481,433 | 200 | header and dates only (same content as raw) |
| https://code.claude.com/docs/en/hooks.md | 301,929 | 200 | grepped (PreSkillShellCommand, if, async) |
| https://code.claude.com/docs/en/hooks-guide.md | 67,092 | 200 | grepped |
| https://code.claude.com/docs/en/settings.md | 46,611 | 200 | not mined (precedence page) |
| https://code.claude.com/docs/en/settings-reference.md | 464,177 | 200 | grepped (denyInsteadOfPrompting, blockWrites, idleCompaction, autoCompactWindow) |
| https://code.claude.com/docs/en/memory.md | 55,365 | 200 | grepped |
| https://code.claude.com/docs/en/mcp.md | 178,331 | 200 | grepped (MCP skills, tasks) |
| https://code.claude.com/docs/en/sub-agents.md | 114,129 | 200 | grepped (effort precedence, frontmatter) |
| https://code.claude.com/docs/en/skills.md | 112,200 | 200 | grepped (name collisions, frontmatter) |
| https://code.claude.com/docs/en/overview.md | 17,554 | 200 | not mined |
| https://code.claude.com/docs/en/tutorials.md | 18,349 | 200 (served as common-workflows.md, same domain) | not mined |
| https://code.claude.com/docs/en/agent-teams.md | 44,265 | 200 | grepped |
| https://code.claude.com/docs/en/agent-view.md | 146,578 | 200 | grepped |
| https://code.claude.com/docs/en/routines.md | 51,261 | 200 | grepped |
| https://code.claude.com/docs/en/worktrees.md | 45,775 | 200 | grepped |
| https://code.claude.com/docs/en/whats-new.md | 14,925 | 200 | read fully; STALE (newest Week 37) |
| https://code.claude.com/docs/en/code-mode.md | 33,130 | 200 | grepped (hooks) — not in registry |
| https://code.claude.com/docs/en/context-window.md | 10,879 | 200 | grepped — registry candidate |
| https://code.claude.com/docs/en/model-config.md | 137,845 | 200 | grepped (fable resolution) — Agent B row |
| https://code.claude.com/docs/llms.txt | 53,591 | 200 | index, 232 pages |
| https://www.anthropic.com/blog | ~35,000 (WebFetch estimate) | 200 | index (newsroom; Sep 9 - Nov 20) |
| https://www.anthropic.com/claude-fable-and-mythos-5-2 | ~50,000 (estimate) | 200 | full |
| https://www.anthropic.com/claude-sonnet-5-5 | ~17,000 (estimate) | 200 | full |
| https://www.anthropic.com/news/donating-agent-skills-to-the-agentic-ai-foundation | ~2,000-2,500 body (estimate) | 200 | full |
| effective-context-engineering, trustworthy-agents, multiagent-systems, claude-code-expertise, effective-harnesses, steering-claude-code, building-effective-agents, writing-tools-for-agents | — | NOT fetched | time-box; evergreen engineering posts last verified 2026-09-02 / 2026-10-08 (within 90 days except the two 2026-09-02 rows, which decay to `unknown` on 2026-12-01) |

- **Warning** — Research source stale: https://code.claude.com/docs/en/whats-new
  returned 14,925 chars (passes the guard), but its newest entry is Week 37
  (Sep 7-11, 2026), about 11 weeks behind the changelog. It cannot be used as
  a digest for this window. Recommendation: keep it, but treat the raw
  CHANGELOG as the sole PRIMARY source and record the staleness in the
  registry.
- **Note** — Registry rows effective-context-engineering and
  trustworthy-agents were last verified 2026-09-02, so they cross the 90-day
  staleness threshold tomorrow. Agent X or Phase 6 should re-verify them.

## Candidate URLs (proposed)

| URL | purpose | Suggested by | Date Added |
|---|---|---|---|
| https://code.claude.com/docs/en/code-mode | Code Mode (2.1.323): REPL tool, hook/permission semantics under scripted tool calls; curl .md 200, 33,130 chars | Agent A | 2026-11-30 |
| https://code.claude.com/docs/en/commands | Built-in commands + bundled skills list; needed to detect user-skill name shadowing (e.g. /code-review) | Agent A | 2026-11-30 |
| https://code.claude.com/docs/en/env-vars | Env var reference (CLAUDE_CODE_SUBAGENT_EFFORT, retry watchdog, idle compaction, progress summaries) | Agent A | 2026-11-30 |
| https://www.anthropic.com/claude-fable-and-mythos-5-2 | Fable 5.2 / Mythos 5.2 launch post (Nov 9 2026); fetched 200, ~50K chars | Agent A | 2026-11-30 |
| https://www.anthropic.com/news/donating-agent-skills-to-the-agentic-ai-foundation | Agent Skills spec governance move (Oct 22 2026); body ~2.3K chars | Agent A | 2026-11-30 |
| https://agentskills.io | Agent Skills open spec home (versioned releases planned); not fetched | Agent A | 2026-11-30 |

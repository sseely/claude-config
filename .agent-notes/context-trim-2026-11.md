# Context trim (2026-11-02)

## Observation: `ENABLE_TOOL_SEARCH=auto` defeats MCP deferral on a 1M window
- **Context**: Auditing `/context all` output (134k at startup, 58k of it MCP tool schemas).
- **Finding**: `auto` is threshold mode: MCP tools load upfront while their
  definitions total under 10% of the context window. On a 1M-token model
  58k is 5.8%, so every tool loaded eagerly and `/context` showed none as
  `(deferred)`. Unset (the default on v2.1.316) defers all MCP tools; only
  names and server instructions enter context.
- **Impact**: Removed the key from `~/.claude/settings.json` `env`. Expect
  the MCP tools line in `/context` to drop to a few k. Do not reintroduce
  `auto` on 1M-window models.
- **Confidence**: High (docs: code.claude.com/docs/en/mcp, "Configure tool search").

## Observation: transcript grep for MCP usage must anchor on `","input"`
- **Context**: Measuring which MCP servers are actually called.
- **Finding**: `grep '"name":"mcp__X__'` over `projects/*/*.jsonl` counts
  tool-definition listings in system reminders, not calls (webstorm showed
  25k hits with 0 real calls). Anchoring on `"name":"mcp__...","input"`
  isolates `tool_use` blocks. Subagent transcripts live under
  `projects/<dir>/<session>/subagents/` and are not matched by `*/*.jsonl`.
- **Impact**: Reuse the anchored pattern for any future usage audit.
- **Confidence**: High.

## Observation: `claudeInChromeDefaultEnabled` lives only in `~/.claude.json`
- **Context**: Turning Chrome-by-default off (docs warn it keeps ~13k of
  browser tools and instructions loaded every session).
- **Finding**: The key is ignored in `settings.json`; `claude config` CLI
  subcommand no longer exists in v2.1.316. Set via `/chrome` menu or by
  editing `~/.claude.json` directly (backup taken in `backups/`).
- **Impact**: Verify with `/chrome` after restart; use `claude --chrome`
  for sessions that need the browser.
- **Confidence**: Medium (direct file edit; not yet confirmed to survive a
  Claude Code rewrite of `~/.claude.json`).

## Observation: no settings key limits which agent files load
- **Context**: 113 agents cost ~10.8k tokens of descriptions at startup.
- **Finding**: `~/.claude/agents/` is scanned recursively with no allowlist
  key; `permissions.deny` `Agent(name)` is not documented to remove the
  description from context. Moving files to a sibling dir
  (`agents-archive/`) is the reliable lever and stays git-tracked.
- **Impact**: 74 agents archived; 38 kept (used in last 30 days, or named
  by `skills/upgrade-deps`, `skills/fix`, `skills/code-review`,
  `skills/forge-app`). `git mv` them back to restore.
- **Confidence**: High.

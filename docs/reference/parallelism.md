# Parallelism — reference

Lookup material for `rules/parallelism.md`. Per-section subagent prompt
guidance lives in `docs/reference/agent-prompt-template.md` (not repeated).

## Subagent limit variables

Verified 2026-10-09 against `code.claude.com/docs/en/env-vars.md`.

| Variable | Default | Doc line | Meaning |
|----------|---------|----------|---------|
| `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` | 20 | ~321 | Subagents running in one session before the Agent tool refuses another (v2.1.217+). Positive integer; invalid values ignored, cannot disable. |
| `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` | 3 | ~327 | Subagent layers below the main conversation. At the limit the Agent tool is withheld except for forks. `1` turns nesting off. v2.1.217-218 defaulted to 1. |

## Resumption detail

- The orchestrator holds the full context and is naming only the delta, so
  a terse follow-up ("continue", "now the tests", a bare filename) is
  intentional. The prior prompt governs everything the follow-up does not
  contradict.
- `SendMessage` to a subagent's name continues it with context intact; a
  fresh `Agent` call starts blank and re-pays the full prompt-structure
  cost. Re-spawn only when a blank slate is wanted. A `fork` inherits the
  parent's full context and prompt cache.
- `ListAgents` enumerates reachable agents, including other local Claude
  Code sessions and, while Remote Control is connected, sessions on other
  machines. Those are independent sessions governed by the
  separate-worktrees rule, not orchestration targets.

## Cost and depth detail

- Token multiples (Anthropic, "How we built our multi-agent research
  system", fetched 2026-11-30): "agents typically use about 4× more tokens
  than chat interactions, and multi-agent systems use about 15× more
  tokens than chats."
- Spawn depth: cap `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` when the third
  level cannot be enumerated in advance, or when an autonomous run or token
  budget needs predictability, and lower
  `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` together with it. The default
  rose from 1 to 3 (see the table above).

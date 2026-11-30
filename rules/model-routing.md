# Model Routing

Match model to task complexity and cost:

| Role | Alias | Effort | Ctx | When |
|------|-------|--------|-----|------|
| Planning / heavy impl | `opus` | `high`/`xhigh` | 1M | Phase 3 decisions, mission decomposition, threat modeling |
| Long-horizon autonomy | `fable` | `high`/`xhigh` | 1M | Mission-brief execution, multi-day sessions |
| Implementation | `sonnet` | `high`/`xhigh`/`medium` | 1M | Feature work, bug fixes, refactoring, codegen |
| Scoring / dedup / validation | `haiku` | `low`-`max` (default `medium`) | 1M | Format checks, dedup by id, grep |

Aliases resolve to: `opus`=`claude-opus-5-5`, `fable`=`claude-fable-5-1`
(v2.1.257+), `sonnet`=`claude-sonnet-5-5`, `haiku`=`claude-haiku-5-5`.
Anthropic API only — Bedrock/Vertex resolve older versions and Foundry's
`opus` is 4.6; pin with `ANTHROPIC_DEFAULT_*_MODEL` there.

> **Haiku cost:** 1M ctx, but prompts over 100K tokens cost more — keep
> Haiku read-sets small (<=50 files is a cost heuristic, not a limit).
> **Version gate:** aliases are baked into the binary. `opus` → Opus 5.5
> on v2.1.280+; `sonnet` → Sonnet 5.5 on v2.1.284+. A session started
> before an upgrade keeps its old mapping — restart long-running sessions
> after upgrading. Confirm `claude --version`.
> **Effort:** set via `effort:` frontmatter, `--effort`, or `/effort`.
> 5.5 models (Opus, Sonnet, Haiku) default to `medium` in Claude Code;
> `effort:` frontmatter or the Agent tool's `effort` parameter is the
> opt-in for `high`. `budget_tokens` is not accepted on Opus 4.7+ and all
> 5.x models (400); thinking is adaptive-only there. `opusplan` = `opus`
> in plan mode, `sonnet` in execution.

Default to Sonnet for implementation unless the task needs deep
multi-path reasoning. Use Haiku aggressively for scoring/formatting, not
for creating. Sonnet 5.5 list price is 50% of Opus 5.5 ($2/$10 vs $4/$20
per MTok, platform.claude.com pricing page). Fable still owns the
long-horizon autonomous row.

**Opus behavioral compensation** — add to the prompt when routing to Opus,
to counteract known tendencies. Basis: validated on Opus 4.x in
production; consistent with the Opus 5 prompting guide's scope advice
(platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5).
Re-audit: `/doctor prompt-audit` (T42).

**Scope discipline:**
- Implement the simplest interpretation; do not infer unstated requirements
- Build only what was asked; no speculative abstractions or extension points
- Work directly; spawn subagents only when the task explicitly requires it
- If scope is ambiguous, implement the minimal interpretation and note it; do not silently expand

**Output shape:**
- A spec, ported source, or enumerated requirement list is NOT ambiguous scope — implement all of it; the above is not license to trim it
- End the prompt per `prompting-quality.md`'s brevity section: "Return only the structured result — no preamble, no trailing summary."

**Fable behavioral compensation** — when routing to Fable, invert the
Opus constraints; its design is the opposite. This overrides
`rules/parallelism.md`'s single-agent default whenever the session model is Fable:

- Describe the outcome, not the steps — over-prescriptive prompts reduce output quality
- Encourage subagents — prefer async sub-agents that keep context over spawn-and-block
- Audit progress claims against tool results; state boundaries explicitly (assessment vs. action)
- Give it a memory surface (a `.md` scratchpad, one lesson per file)
- Turns run minutes at higher effort — plan async check-ins
- Thinking is always-on: omit the `thinking` param

Fable falls back to an older Opus (biology/cybersecurity flags map to different models; see the model-config doc) when safety classifiers trigger — security-adjacent runs see frequent reroutes.

**Anti-patterns:**

| Anti-pattern | Why | Fix |
|---|---|---|
| Opus for trivial edits | 5–10× cost, no gain | Sonnet; Opus for multi-path only |
| Max thinking for routine tasks | 2–4× tokens | Adaptive only for 3+ approaches |
| Haiku for code generation | More fix loops | Sonnet minimum for code writes |
| Haiku for scoring that must read source | Misses defects | Scoring that must read source = sonnet (as `/code-review` does); haiku for format/dedup by id and pass/fail checks |
| Tool list >8 per agent | Decision paralysis | 3–5 tools; see MCP carve-out |

## MCP carve-out on the >8 tool limit

A **cohesive MCP tool group** counts as one capability against the >8
limit. A group qualifies when its tools come from a single MCP server,
serve one capability the agent needs, and would be selected as a set —
Serena's navigation tools qualify, as do `forge-app-developer`'s.

Two unrelated MCP servers on one agent are two capabilities; the limit
applies normally to tools outside a qualifying group.

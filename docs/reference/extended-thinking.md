# Extended thinking — reference

Lookup material for `rules/extended-thinking.md`.

## Self-refine provenance

- Source: Self-Refine, NeurIPS 2023 (arxiv:2303.17651).
- Reported on older models: two to three draft/critique/refine passes gave
  roughly 20% quality improvement; returns diminish sharply after that.
  Treat the figure as MEDIUM confidence and not validated on Opus 5.
- Scope in the rule (`low`/`medium` effort only) follows the Opus 5
  prompting guide and the Tier 1 finding that at `xhigh`/`max` Sonnet 5.5
  starts its own review rounds and reviewer subagents, so explicit
  self-refine passes are redundant there (P3-41).

## Opus 5 over-verification (retrieved 2026-10-09)

`platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5`,
sections "Task scope and over-verification" and "Self-correction":
Opus 5 verifies its own work unprompted; explicit verification steps and
"double-check your answer" / "re-verify before responding" instructions
compound with that behavior and add cost. Remove them rather than add
re-check passes; raise `effort` if more care is needed.

## Autonomous self-assessment rationale

The "3 or more significantly different approaches" gate exists because
autonomous runs have no human to catch a wrong early branch. The action is
to write the trade-offs out (decision journal) rather than "invoke extended
thinking": a running model cannot raise its own effort, and on 5.x models
thinking is adaptive-only, so effort is set by the caller (P3-10). Examples that
qualify: choosing between a new table, a JSON column, or an external store;
in-place edit vs. expand-contract migration vs. new service. Examples that
do not: naming, picking between two equivalent libraries already in the
repo, ordering independent edits.

## Ask-phrases

Moved out of the rule (P3-10): think-more phrases are unreliable on 5.x
models; set `effort` first, and use these only for one-off nudges.

- "Think through the trade-offs before recommending an approach."
- "Take your time — accuracy matters more than speed here."
- "Take as long as you need" (one-off requests; raises thinking depth).

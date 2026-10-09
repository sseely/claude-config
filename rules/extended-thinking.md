# Extended Thinking

Use extended thinking when decision quality matters more than latency:
architecture trade-offs, ambiguous bugs, mission planning, threat
modeling, multi-cause performance analysis. Skip it for routine or
obvious-cause work (commits, simple fixes, one-solution tasks).

Request it explicitly: "Think through the trade-offs before recommending
an approach." Set depth via `effort:` frontmatter or `/effort`; raise to
`xhigh`/`max` for the hardest multi-path decisions. Per-model defaults:
`model-routing.md`.

## Self-refine

On Sonnet/Haiku outputs where quality matters more than speed, draft,
critique against the requirements, then refine (2-3 passes max). On Opus
5+ do not add explicit re-check passes; raise effort instead. Apply to
architecture proposals, security analyses, and test plans — not routine
edits or commits.

## Self-assessment trigger

When operating autonomously (no human to prompt): if uncertain which of
**3 or more significantly different approaches** to take — where
"significantly different" means the choice affects multiple files,
changes the data model, or is expensive to reverse — invoke extended
thinking before committing to one. Single-path decisions and routine
operations don't qualify regardless of complexity.

Provenance and rationale: `docs/reference/extended-thinking.md`.

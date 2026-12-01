# Extended Thinking

Thinking is adaptive-only on 5.x models; effort is the lever. Raise
effort (`xhigh`/`max`) for architecture trade-offs, ambiguous bugs,
mission planning, threat modeling; defaults per model in
`model-routing.md`. Keep routine or obvious-cause work (commits, simple
fixes, one-solution tasks) at the default.

## Self-refine

Applies at `low`/`medium` effort only, and only where quality matters
more than speed: draft, critique against the requirements, then refine
(2-3 passes max). At `xhigh`/`max` the model reviews itself; do not add
explicit re-check passes, raise effort instead. Apply to architecture
proposals, security analyses, and test plans, not routine edits or
commits.

## Self-assessment trigger

When operating autonomously (no human to prompt): if uncertain which of
**3 or more significantly different approaches** to take — where
"significantly different" means the choice affects multiple files,
changes the data model, or is expensive to reverse — write out each
approach's trade-offs (decision journal in autonomous mode) before
choosing. Single-path decisions and routine operations don't qualify
regardless of complexity.

Provenance and rationale: `~/.claude/docs/reference/extended-thinking.md`.

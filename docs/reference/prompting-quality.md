# Prompting quality — provenance and rationale

Lookup material for `rules/prompting-quality.md`. Confidence tags follow
`rules/research-sources.md`.

## Model-floor and tokenizer (retrieved 2026-10-09)

- Tokenizer: the current tokenizer was introduced with Claude Opus 4.7;
  1M tokens is ~555k words on it versus ~750k before (~1.35x tokens for
  the same text). Applies to Opus 4.7+, all 5.x models, Haiku 5.5.
  Source: `platform.claude.com/docs/en/models/overview`, "Context window"
  note. **HIGH** (Tier 1).
- Long context: the Opus 5 guide states instruction following, tool
  calling and reasoning "stay consistent throughout" the 1M window.
  Source: `platform.claude.com/docs/en/build-with-claude/prompt-engineering/
  prompting-claude-opus-5`, "Long-context work". **HIGH** for Opus 5.

## Agent context budget — file-count caps

- arxiv:2509.21361 supports capping the per-agent inventory (20-30 files)
  and passing line ranges. **MEDIUM**: the paper shows a stronger effect
  than "attention dilution" as a named mechanism; that phrase is this
  repo's gloss, not the paper's.
- arxiv:2607.19257 (preprint): reports a recall cliff between ~64k and
  ~128k tokens on some models. **LOW** (Tier 4 preprint). Contradicted for
  Opus 5 by the guide above, so the rule says split on evidence (a recall
  probe that degrades), not on a fixed token count.

## Constraint budget — MOSAIC

- arxiv:2601.18554 (MOSAIC) studies compliance versus number of hard
  constraints. The 1-6 / 7-15 / >15 tiers are interpolated from its
  findings, not stated verbatim in the abstract: **LOW-MEDIUM**
  traceability.
- Caveat: the bands are qualitative and come from models up to Claude 3.7.
  Treat 6 as a conservative working limit, not a measured threshold on
  current models.
- "Place hard constraints last in a long prompt" follows the Opus 5
  guide's advice to repeat the key instruction near the end of a long
  system prompt (verbosity section). **MEDIUM**.

## Register shifting

The three-tier verb ladder (audit/verify vs review/check vs look
at/consider) is a heuristic from the maintainer's practice. No external
cite; **LOW**. It is kept because it is cheap and costs nothing when
wrong.

## Brevity constraints

- arxiv:2604.00025 (preprint, open models only, not validated on planning
  tasks or Opus-tier agents): brevity constraints yield up to 26pp
  accuracy gain on math/science benchmarks. **LOW** for this repo's use.
- Opus 5 guide, "Response length and verbosity": Opus 5 default
  user-facing responses run longer than prior Opus models; effort controls
  thinking, not visible length; prompt for length explicitly and, in a long
  system prompt, add a short reminder near the end. Also "Written
  deliverable length" for files written to disk. **HIGH** (Tier 1,
  retrieved 2026-10-09). This is the primary support for the rule's
  brevity bullets.

## Positive instruction and over-prescription

- The Opus 5 guide: positive examples of the desired style "tend to be
  more effective than instructions about what not to do" (progress-update
  section); scope can be constrained explicitly ("deliver what was asked,
  at the scope intended"). Basis for pairing each prohibition with a
  positive alternative and its reason. **HIGH**.
- Same guide: explicit verification / double-check instructions cause
  over-verification on Opus 5 — do not add them to prompts routed there.

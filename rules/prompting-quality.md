# Prompting Quality

Provenance and evidence: `~/.claude/docs/reference/prompting-quality.md`.

## Constraint keywords

Use at least one per non-trivial request: Scope ("only", "limit to"),
Prohibitions ("do not", "avoid", "without"), Requirements ("must", "always",
"ensure"), Format ("in under N lines", "as a table", "no prose"). Pair each
prohibition with the positive alternative and the reason.
Reserve 'never' for true absolutes; where an exception is acceptable, write
'ask before X'. Plain lowercase requirement words are fine; avoid all-caps or
emphatic escalation (`CRITICAL`, `MUST`), which overtriggers 4.7+/5.x models.

Weak: "Update the auth handler." Strong: "Update the auth handler to
accept Bearer tokens, leaving the session logic and every other handler
unchanged (other handlers have their own tests)." Also state the file or
symbol, the reason ("why"), and the boundary (what must not change).

## Instruction bloat

Keep CLAUDE.md **under 200 lines** (code.claude.com/docs/en/memory). Audit
periodically: drop stale instructions, consolidate duplicates, push
project-specific rules to project-level CLAUDE.md files. The aggregate
resident footprint of `rules/` is the larger cost. `paths:` frontmatter scopes
a rule to matching file reads; it is used where measured working (see
`docs/fleet/charter.md` AD-1 for the current list). Elsewhere the mitigations
are dedup across files and moving lookup depth to `~/.claude/docs/reference/`. The cap
is stated in `docs/fleet/charter.md`, checked in `hooks/quality-gate.sh`.

## Agent context budget

- Cap file inventory at 20-30 files per agent; split larger inventories.
  Find lines with grep/Serena; attaching 30+ files floods context
- Pass line ranges, not whole files: `src/api/subscribe.js:15-40`
- If the read-set exceeds 30 files, split the task into two agents
- 4.7+ tokenizer (Opus 4.7, all 5.x, Haiku 5.5): ~1.3x tokens vs 4.6 and
  earlier — file-count caps hold, budget tokens accordingly
- One preprint (arxiv:2607.19257) reports a 64-128k recall cliff on some
  models; the Opus 5 guide documents consistent behavior to 1M. Split on
  evidence (degraded recall in a probe), not a fixed token trigger.

## Constraint budget

Keep each section of a rule file, agent prompt, or skill phase to **≤6
hard prescriptive constraints**; if it needs more, split it into named
sub-sections, each with ≤6 items. Numbered sequential steps are exempt.
Place hard constraints last in a long prompt. The 1–6 / 7–15 / >15 bands
are qualitative, from MOSAIC (models ≤ Claude 3.7).

## Register shifting

- **Tier 1 — systematic scan**: `audit`, `verify`, `critically analyse`,
  `enumerate`, `identify all`
- **Tier 2 — standard**: `review`, `check`, `describe`, `summarize`
- **Tier 3 — advisory** (often ignored under pressure): `look at`,
  `note`, `consider`, `mention`

Use Tier 1 for security audits, architecture reviews, test plans. Never
use Tier 3 when you need the result acted on.

## Scale-aware brevity constraints

Opus-tier models over-elaborate without an explicit constraint (Opus 5
guide, verbosity section; evidence in `~/.claude/docs/reference/prompting-quality.md`).

- Every Opus agent prompt should include: "Return only the structured
  result — no preamble, no trailing summary."
- Specify output shape explicitly: "one line per finding, no prose"
  beats "Report findings"
- Replace "explain X" / "summarize Y" with "state X" / "list Y"

**Exception:** when the reasoning trace is the deliverable (architecture
proposals, extended thinking), verbosity is appropriate.

## Session work-type boundaries

Suggest `/clear` or a new session to the user when switching between
substantially different domains.

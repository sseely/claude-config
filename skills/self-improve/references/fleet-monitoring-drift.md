# Fleet monitoring and lifecycle drift

Agent B runs this each `/self-improve` execution, in addition to its
generic model/API-surface duties in
[phase1-research-agents.md](phase1-research-agents.md#agent-b--model-version-and-api-surface-changes).
Self-contained, readable without `SKILL.md` open, same bar as
[nist-refresh.md](nist-refresh.md).

## What Agent B additionally checks

Two comparisons — the first needs one fetch of the deprecations page, the
second is local and read-only (see "No new fetch budget" below):

1. **Model-deprecation drift.** Build the deprecated set defined in
   `docs/fleet/lifecycle.md`'s "Model and API-surface monitoring (MANAGE
   3.2)" section: every model ID or alias with status `Deprecated` or
   `Retired` on the model-deprecations page Agent B fetches each run. Compare
   it directly against the `model:` frontmatter field of every file under
   `agents/**/*.md` and every model value in `settings.json`. A member of the
   deprecated set that still appears in any of those is drift.
2. **Unmeasured monitoring signal.** Read `docs/fleet/monitoring.md`'s five
   sections (MEASURE 1.2, MEASURE 2.4, MEASURE 3.1, MANAGE 4.1, MANAGE 4.3)
   for the metrics, gates, and cadences each one names as already defined.
   For each named signal, check `.agent-notes/` for evidence it has actually
   been measured — a note, a gate result, a recorded value — within the last
   self-improve cycle (since the newest dated Agent B note,
   `.agent-notes/self-improve-<date>-phase1-B.md`, or since repo history began
   if none exists). A
   signal `monitoring.md` defines but that has no corresponding
   `.agent-notes/` evidence of measurement is drift. `monitoring.md` already
   labels several of its own gaps "unverified intention" (e.g. MEASURE 1.2's
   scheduled-trigger gap, MEASURE 3.1's not-yet-created risk register) —
   those are not new drift, they are pre-declared and out of scope for this
   check; only flag a signal `monitoring.md` presents as *already existing*
   that nonetheless has no measurement evidence.

## The two drift conditions

Each condition names its detection and the severity of the
`code-review-tasks.md` entry it produces:

1. **Deprecated model still referenced** — a member of the deprecated set
   (status `Deprecated` or `Retired` on the model-deprecations page) is still
   present in an agent's `model:` field or in `settings.json`. Detection:
   string compare between the deprecated set and every `agents/**/*.md`
   frontmatter `model:` value and `settings.json` model value. Produces a
   **Must-fix** task: update the agent's `model:` field to a current alias
   or ID, per the routing table in `rules/model-routing.md`. Must-fix because
   a deprecated model reference can fail at dispatch time, not just read as
   stale.
2. **Monitoring signal unmeasured for >1 cycle** — a signal
   `docs/fleet/monitoring.md` presents as already-defined (not one it
   already labels "unverified intention") has no `.agent-notes/` evidence
   of measurement across two or more consecutive self-improve runs.
   Detection: absence in `.agent-notes/` for the signal's name or synonym
   across both the current and immediately prior cycle. Produces a
   **Should-fix** task: either produce the missing measurement or downgrade
   the section in `monitoring.md` to "unverified intention" so the doc
   stops overstating what's measured. Should-fix, not Must-fix — an
   unmeasured signal is a monitoring gap, not a broken reference.

## No new fetch budget

The first check needs one fetch: the model-deprecations page. Agent B has no
fetch cap, so this does not count against Agent C's 3-URL-per-run NIST fetch
cap (`nist-refresh.md`); the fetch follows the "Fetch guard" in
[phase1-research-agents.md](phase1-research-agents.md#agent-b--model-version-and-api-surface-changes).
The second check stays local: `docs/fleet/monitoring.md` plus a local
`.agent-notes/` scan, no HTTP fetch, no WebSearch.

## Outputs

Both drift conditions fold into `.agent-notes/self-improve-phase1-B.md` —
the same file Agent B already writes
(the "Phase 1 completion" paragraph of `skills/self-improve/SKILL.md`), not a new filename. AD-10 freezes
`.agent-notes/self-improve-phaseN-*` names; this check adds a section to
existing content, it never creates
`self-improve-phase1-fleet.md` or any other new output. From there,
findings flow through the normal Phase 3 dedup pass into
`code-review-tasks.md` at their stated severity, exactly like every other
Agent B finding — this check introduces no new phase, no new agent letter,
and no new report path.

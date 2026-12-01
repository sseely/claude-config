# /self-improve 2026-11-30 — decisions made while the user was away

The user asked for autonomous decisions "like /issue-queue", reviewed afterwards,
covering the audit, the resulting mission, and accepting new research sources.

| # | Time | Decision | Why |
|---|------|----------|-----|
| 1 | 18:05 | Accepted Agent X's registry changes as written: 10 new candidates, 20 queue candidates promoted, 0 demoted. | User pre-authorised accepting new sources; each promoted URL passed the fetch guard (200, ≥ thin-content bar). |
| 2 | 18:06 | Built-in auditor (Phase 2 Step 0) re-run once after the first run was killed with the orchestrator fork: three `claude -p` commands in parallel, `--model sonnet`, 180 s timeout each. `/doctor prompt-audit` timed out again and is recorded `not run`. | The reference says an unavailable command is recorded, not a stop condition; one retry matches the crash-handling rule. |
| 3 | 18:06 | Left the two live queue drivers alone (dot-engine review of #203, plantuml-engine planning of #222). | Not part of this run; never kill a driver. |
| 4 | 18:06 | Permission and settings changes found by the audit are not applied by the autonomous mission; they go to the user in the final summary. | `~/.claude/.claude/settings*.json` deny edits to settings files and the template, and the auto-mode classifier refused a scripted permissions edit earlier today. Loosening or tightening permissions is the user's call. |
| 5 | 18:20 | Rejected Agent H's "delete the undated self-improve-phase1-*.md notes" finding. | Those are this run's phase outputs (written 17:56-18:04 today), not duplicates of the prior run's dated renames. |
| 6 | 18:25 | Delegated Phase 3 synthesis to one Opus agent (inline scoring, no separate scorer), started in parallel with Agent I. Findings that change permissions/hook wiring are tagged `[user-decision: permissions]`, product calls `[user-decision: product]`; the mission skips both. | ~200 KB of notes and >20 findings: SKILL.md routes this to Opus. Phase 3 does not read Agent I's table, so waiting for I would only add wall-clock. |

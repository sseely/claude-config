# Architecture

## Blast radius — think system-first, files-last

When assessing impact, work outward from the center:

1. **Data model** — does this change a schema, data format, or storage
   structure? What reads the old format? What migration is required?
2. **API contracts** — does this change request/response shapes, status
   codes, or field semantics? Who are the consumers (other services,
   mobile clients, third parties)?
3. **Service dependencies** — does this add, remove, or change a call
   to another service? What is the failure mode if that dependency is
   unavailable?
4. **Files** — which source files change? (This is where most reviews
   start; it should be the last concern, not the first.)

A change that touches 3 files but breaks an undocumented API contract
is far more dangerous than one that touches 30 files internally.

## Architecture Decision Records (ADRs)

Write an ADR when a decision affects multiple services/teams, changes a
data model or API contract, adds a new runtime service/framework
dependency, is expensive to reverse,
or contradicts an existing pattern. Format: `~/.claude/docs/reference/architecture.md`.

## Fitness functions

Fitness functions: automated tests verifying architectural invariants in
CI. Examples: 'no cross-handler imports', 'auth middleware on all
handlers', 'no direct DB access outside repository/'. Express every
architectural constraint as a lint/import check/test — not code review.

## Reversibility

**Reversibility premium:** prefer reversible decisions. When two
approaches are otherwise equivalent, choose the one that's easier to
undo.

Mark irreversible decisions explicitly:
```
// IRREVERSIBLE: once deployed, existing records cannot be migrated back.
// See ADR-042 for the decision rationale.
```
Irreversible changes require an ADR, a rollback plan in the PR, and
staged rollout (dark launch or feature flag) where possible.

## Backwards compatibility and migrations

Choose the migration pattern and write the rollback path before the
forward path. Taxonomy and patterns: `~/.claude/docs/reference/architecture.md`.

## Evolutionary architecture

Hide what is likeliest to change behind an interface, limit coupling, prefer composition over inheritance, and design explicitly for team-ownership seams (Conway's Law): `~/.claude/docs/reference/architecture.md`.

## When to escalate

Stop and get architectural review (not just code review) when:
- A proposed change would cross a service boundary not in the current
  design
- A proposed change would require modifying a published API contract
- A proposed change requires a database migration on a table with > 1M
  rows or accessed by multiple services
- Two valid approaches exist and the choice affects multiple teams

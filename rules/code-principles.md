# Code Design Principles

## Build to the defined scope — no more, no less

Before building, identify what defines "done":

- **An external source defines it** — a spec, a ticket enumerating
  requirements, a library or codebase being ported/translated, an API
  contract. Completeness IS that source. Every item is required;
  omitting one is a bug, not a simplification. Do not judge listed
  items as unnecessary and drop them.
- **You are making the design choice** — greenfield, no enumerated
  source. Build what was asked. No speculative abstractions, no config
  knobs with one caller, no extension points for needs nobody stated.
  When a real future requirement arrives, refactor then.

Two equal failure modes: trimming a required item because it "looks
unused," and inventing an unrequested one because it "might help."

## SOLID

Single Responsibility, Open/Closed (extend by adding code), Liskov
Substitution, Interface Segregation (narrow interfaces), Dependency
Inversion (depend on abstractions): `docs/reference/code-principles.md`.

## Defensive code

Don't write guards for states that genuinely cannot occur — but
"cannot occur" means provable from a type, a caller contract quoted in a
comment, or an assertion at the boundary, not merely "shouldn't."

- No error handling or fallbacks for states that cannot occur given
  surrounding invariants — trust internal code and framework guarantees
- No null checks on values the type system or caller contract guarantees
  are non-null
- No validation at internal call sites — validate at system boundaries
  (user input, external APIs) only; don't re-validate between layers
  that share the same invariants

## No magic strings or literals in production code

Any string, number, or value with domain meaning that appears in
more than one place belongs in a named constant, enum, or config
entry — not repeated inline.

**Examples:**
- HTTP status codes used in multiple places → named constant
- Table names, column names referenced in multiple queries → constant
- Repeated timeout/limit values → config or named constant
- Feature flag keys, event names, cookie names → enum or const map

When you spot a repeated literal while working on something else,
extract it now.

## HTTP clients

Prefer native `fetch`; add libraries only when fetch is insufficient.
Flag `XMLHttpRequest`, `require('http')`, or unnecessary HTTP libraries
when native fetch would work (runtime table: reference doc).

Dead code: see `pr-workflow.md` — Pre-existing violations section.
## Complexity limits (hook-enforced)

These are not advisory. `hooks/check-complexity.py` runs as a
`PostToolUse` hook on every `Write`/`Edit` and **blocks** the write when
a threshold is exceeded (500-line files, 30 NLOC functions, CCN 10,
5 params) — not restated here. Write to the limits from the start rather
than discovering them by being blocked.

Skipped: test, fixture, mock, vendor, build dirs. Function-level checks
need `lizard` (hook asks permission to run `hooks/setup-complexity.sh`).
For ported code we do not own, add a path/glob to `hooks/complexity-ignore`
— never to silence a limit in code we own. Detail: reference doc.

## Naming

- Folder layout: `src/{api,services,repository,models,lib,workers,config}`,
  `test/helpers/`. Deviations documented in the project's CLAUDE.md.
- Symbol case: camelCase (functions/variables), PascalCase
  (classes/interfaces), UPPER_SNAKE_CASE (module-level constants).
- DB naming: indexes `idx_<table>_<columns>`, foreign keys
  `fk_<table>_<ref>`; tables/columns snake_case.

Detail (file-naming table, test colocation):
`docs/reference/naming-conventions.md`.

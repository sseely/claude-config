# Code principles — SOLID, HTTP clients, complexity hook detail

Lookup material for `rules/code-principles.md`. The binding rules (scope,
defensive code, magic literals, naming, hook limits) are always resident;
this holds the expansions moved out of the rule file.

## SOLID

- **Single Responsibility** — a module, class, or function does one
  thing. If you need "and" to describe what it does, split it.
- **Open/Closed** — extend behavior by adding code, not modifying
  existing code. Prefer composition over inheritance.
- **Liskov Substitution** — subtypes must be substitutable for their
  base types without breaking callers.
- **Interface Segregation** — prefer narrow, focused interfaces over fat
  ones. Callers shouldn't depend on methods they don't use.
- **Dependency Inversion** — depend on abstractions, not concretions.
  High-level modules shouldn't import low-level implementation details.

## HTTP clients by runtime

Prefer native `fetch`. Add libraries only when fetch is genuinely
insufficient.

| Runtime | Use | Library fallback |
|---------|-----|-----------------|
| Workers / edge | `fetch` | none — libraries won't bundle |
| Node 18+ | `fetch` | `ky` or `axios` if retry/interceptors needed |
| Browser | `fetch` | none unless project-standardized |
| Deno / Bun | `fetch` | none |

Flag `XMLHttpRequest`, `require('http')`, or unnecessary HTTP libraries
when native fetch would work.

## Complexity hook detail

`hooks/check-complexity.py` checks `.py`, `.js`, `.ts`, `.jsx`, `.tsx`,
`.go`, `.rs`, `.java`, `.cs`, `.cpp`, `.c`, `.h`, `.swift`, `.kt`, `.rb`,
`.php`. Test, fixture, mock, vendor, and build directories are skipped.
The file-length check is self-contained; the function-level checks need
`lizard` — when absent the hook blocks and asks permission to run
`hooks/setup-complexity.sh`, which installs it into `hooks/.venv`.

For code we port but do not own — where upstream's structure must be
preserved — add a path prefix or glob to `hooks/complexity-ignore`, one
per line. That file is for faithful-port discipline, not for silencing an
inconvenient limit in code we do own.

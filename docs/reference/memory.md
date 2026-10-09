# Memory — what not to write to .agent-notes

Lookup material for `rules/memory.md`. The write-triggers, entry template
and read-first protocol are always resident; this is the exclusion list.

Do not write to `.agent-notes/`:

- Task-specific context with no future relevance
- Temporary state (build broken, service down, PR pending)
- Derivable from source code or docs without significant effort
- Who changed what (use `git log` / `git blame` instead)

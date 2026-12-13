# Code Navigation with LSP

LSP plugins are installed: typescript-lsp, pyright-lsp, rust-analyzer-lsp,
csharp-lsp, jdtls-lsp, clangd-lsp. No LSP is installed for Go, PHP,
Ruby, or PowerShell — use Serena or ast-grep there. These provide
semantic navigation that is faster and more precise than text search.

**Priority order for code search:**
1. **LSP** — types, and every use of a known symbol. Load it with ToolSearch.
2. **ast-grep** — definitions, calls, and code shapes:
   ```sh
   ast-grep outline src/a.ts                  # symbols in a file
   ast-grep run -p 'foo($$$)' --lang ts src   # calls; $O.foo($$$) for methods
   ```
   No match may mean a wrong pattern (`foo($$$)` finds nothing in C): use the
   rule form in `~/.claude/docs/reference/lsp.md` before trusting an empty result.
3. **Grep/Glob** — text, docs, logs, several names at once, unknown names.

`hooks/gate-code-search.py` blocks a Bash grep or rg for one call or definition once
and gives the ast-grep command; run that.

## Diagnostics

After every file edit, LSP automatically reports type errors and
warnings. Do not run a separate build step to check for type errors —
read the diagnostics that LSP already pushed. Fix all reported errors
before moving on.

## Subagent note

Agents whose `tools:` allowlist omits LSP (most fleet agents) lack the
LSP tool; agents with `tools: *` inherit it. Otherwise use Serena MCP tools: `find_symbol`,
`get_symbols_overview`, `find_referencing_symbols`, `find_file`,
`search_for_pattern`, `replace_symbol_body`, `insert_after/before_symbol`,
`safe_delete_symbol`, `rename_symbol`. Use `ast-grep` (not Grep) for
structural searches. After edits, run the project's typecheck command
(`tsc --noEmit`, `mypy`, etc.) as the quality bar. Serena is registered
at user scope, so it's available in every project — if `find_symbol` is
missing, verify with `claude mcp list` before falling back to Grep.

<!-- Code review: path-scoped rules load on Read/Write/Edit; Serena-only edits may skip them. Revisit if an InstructionsLoaded probe shows no load after replace_symbol_body. -->
<!-- Code review: MCP client v2 only since 2.1.323. Revisit if serena fails to connect after an upgrade. -->

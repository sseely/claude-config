#!/usr/bin/env bash
# project-init.sh — Initialize memory + Serena for the current project.
# Runs as an async UserPromptSubmit hook; all operations are idempotent.
# Acts only at git repo roots under PROJECT_INIT_ROOTS (colon-separated,
# default $HOME/git:$HOME/.claude). Serena is registered at user scope, so no
# per-project .mcp.json is written.

set -euo pipefail
# Code review (2026-09-02): CLAUDE_CODE_NEW_INIT=1 (interactive multi-phase /init) is unused. Revisit the next time a project is bootstrapped from scratch.
mkdir -p ~/.claude/logs
# Fail-safe: setup errors must never block the user's prompt.
trap 'echo "[project-init] error at line $LINENO — see ~/.claude/logs/project-init.err" >> ~/.claude/logs/project-init.err 2>/dev/null; exit 0' ERR

PROJECT_DIR="$(pwd)"

# Only act inside git repos
if ! git -C "$PROJECT_DIR" rev-parse --git-dir > /dev/null 2>&1; then
  exit 0
fi

# Repo roots only (S-014): a subdirectory of a repo must not be initialized.
TOPLEVEL="$(git -C "$PROJECT_DIR" rev-parse --show-toplevel)"
PROJECT_REAL="$(cd "$PROJECT_DIR" && pwd -P)"
TOPLEVEL_REAL="$(cd "$TOPLEVEL" && pwd -P)"
if [ "$TOPLEVEL_REAL" != "$PROJECT_REAL" ]; then
  exit 0
fi

# Only inside allow-listed prefixes.
ALLOWED=0
IFS=':' read -r -a INIT_ROOTS <<< "${PROJECT_INIT_ROOTS:-$HOME/git:$HOME/.claude}"
for root in "${INIT_ROOTS[@]}"; do
  [ -n "$root" ] || continue
  root_real="$(cd "$root" 2>/dev/null && pwd -P)" || continue
  case "$PROJECT_REAL/" in
    "$root_real"/*) ALLOWED=1; break ;;
  esac
done
[ "$ALLOWED" -eq 1 ] || exit 0

# Already initialized: nothing to do (skips language detection).
if [ -d "$PROJECT_DIR/.agent-notes" ] && [ -f "$PROJECT_DIR/.serena/project.yml" ] \
  && grep -qF '.serena/cache' "$PROJECT_DIR/.gitignore" 2>/dev/null; then
  exit 0
fi

# ── 1. .agent-notes/ ──────────────────────────────────────────────────────────
if [ ! -d "$PROJECT_DIR/.agent-notes" ]; then
  mkdir -p "$PROJECT_DIR/.agent-notes"
  touch "$PROJECT_DIR/.agent-notes/.gitkeep"
fi

# ── 3. Language detection (for Serena) ────────────────────────────────────────
DETECTED_LANGS=()
if [ -f "$PROJECT_DIR/package.json" ]; then
  DETECTED_LANGS+=(javascript typescript)
fi
if [ -f "$PROJECT_DIR/pyproject.toml" ] || [ -f "$PROJECT_DIR/requirements.txt" ] || [ -f "$PROJECT_DIR/setup.py" ]; then
  DETECTED_LANGS+=(python)
fi
if [ -f "$PROJECT_DIR/Cargo.toml" ]; then
  DETECTED_LANGS+=(rust)
fi
if [ -f "$PROJECT_DIR/go.mod" ]; then
  DETECTED_LANGS+=(go)
fi
if [ -f "$PROJECT_DIR/pom.xml" ] || [ -f "$PROJECT_DIR/build.gradle" ] || [ -f "$PROJECT_DIR/build.gradle.kts" ]; then
  DETECTED_LANGS+=(java)
fi
if find "$PROJECT_DIR" -maxdepth 3 -name "*.csproj" 2>/dev/null | grep -q .; then
  DETECTED_LANGS+=(csharp)
fi

LANGS_YAML="[]"
if [ ${#DETECTED_LANGS[@]} -gt 0 ]; then
  joined=$(printf '%s, ' "${DETECTED_LANGS[@]}")
  joined="${joined%, }"
  LANGS_YAML="[$joined]"
fi

# ── 4. .serena/project.yml ────────────────────────────────────────────────────
if [ ! -f "$PROJECT_DIR/.serena/project.yml" ]; then
  mkdir -p "$PROJECT_DIR/.serena"
  PROJECT_NAME="$(basename "$PROJECT_DIR")"
  printf "project_name: \"%s\"\nencoding: \"utf-8\"\nlanguages: %s\n" \
    "$PROJECT_NAME" "$LANGS_YAML" > "$PROJECT_DIR/.serena/project.yml"
fi

# ── 5. .gitignore — ensure .serena/cache/ is excluded ─────────────────────────
GITIGNORE="$PROJECT_DIR/.gitignore"
if [ -f "$GITIGNORE" ]; then
  if ! grep -qF '.serena/cache' "$GITIGNORE"; then
    printf '\n.serena/cache/\n' >> "$GITIGNORE"
  fi
else
  printf '.serena/cache/\n' > "$GITIGNORE"
fi

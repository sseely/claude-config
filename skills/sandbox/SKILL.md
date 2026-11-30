---
name: sandbox
description: >
  Run a Claude Code mission brief or task prompt inside an isolated Docker
  container with --dangerously-skip-permissions. Retrieves secrets from
  macOS Keychain, assembles a task-specific Dockerfile, stages and mounts a
  minimal ~/.claude profile read-only (CLAUDE.md, rules/, hooks/,
  templates/ — never the full fleet or session transcripts), and uses a
  persistent named volume for resumability.
  Usage: /sandbox [session-name] [repo-url] [task-prompt or brief-path]
disable-model-invocation: false
allowed-tools: Bash, Read, Write, Glob
---

# Sandbox

Run a task or mission brief in an isolated Docker container with full Claude Code autonomy.

## Phase 1 — Parse arguments

Parse `$ARGUMENTS` which may contain 1-3 parts in any order:

- `SESSION_NAME` — optional identifier for this sandbox session. Any
  single token that is not a URL or file path (e.g. `auth-refactor`,
  `fix-payments`). If not present, default to `sandbox`.
- `REPO_URL` — a git clone URL (starts with `https://`, `git@`, or `ssh://`).
  If not present, run:
  ```bash
  git remote get-url origin
  ```
  Use that value. If the command fails, stop:
  > No repo URL provided and no git remote found in the current directory.
  > Usage: /sandbox [session-name] [repo-url] [task-prompt or brief-path]
- `TASK_PROMPT` — the remaining text after extracting SESSION_NAME and REPO_URL.
  If it ends in `.md` or `/README.md`, treat it as a file path: read the file
  and use its content as the prompt. If the file does not exist, stop:
  > Brief file not found: [path]

Document what was parsed before proceeding:
```
Parsed:
  SESSION_NAME: auth-refactor
  REPO_URL:     https://github.com/org/repo.git
  TASK_PROMPT:  [first 120 chars of prompt or "(from file: path)"]
```

## Phase 2 — Validate Keychain secrets

For each required secret, run:
```bash
security find-generic-password -a "$USER" -s "SECRET_NAME" -w 2>/dev/null
```

If a value is empty or the command returns non-zero, print the fix command and
STOP before running anything else:
```
Missing Keychain secret: SECRET_NAME
Fix: security add-generic-password -a "$USER" -s "SECRET_NAME" -w "your-value-here"
```

**Required:** `GITHUB_ORG_TOKEN`
**API credentials (one set):** `ANTHROPIC_API_KEY` OR all three
`AWS_ACCESS_KEY_ID` + `AWS_SECRET_ACCESS_KEY` + `AWS_DEFAULT_REGION`

Check all keys. For each missing key, print the fix command:
```
security add-generic-password -a "$USER" -s "KEY_NAME" -w "value"
```
Report all missing keys at once, then STOP.

**Optional — Jira ticket linking:** if `JIRA_TICKET` is already set in the
shell environment (exported by the user before invoking `/sandbox` — this
skill does not parse it as a positional argument in Phase 1), validate the
3 Atlassian Keychain secrets using the same pattern as above:
`ATLASSIAN_API_TOKEN`, `ATLASSIAN_EMAIL`, `ATLASSIAN_BASE_URL`. If
`JIRA_TICKET` is unset, skip Atlassian validation entirely — do not check
or report on these 3 secrets.

Each Bash call is a fresh shell, so shell variables do not survive between
calls. Assemble Phases 2-7 into ONE Bash invocation (a single script block
built phase by phase), re-fetching each secret from Keychain inside it and
exporting it there. Never write a secret to disk. Phase 8 runs in separate
calls and needs only the non-secret values (`SESSION_NAME`, `EXIT_CODE`).

## Phase 3 — Detect languages in target repo

If `REPO_URL` is a remote URL, clone it to a temp directory:
```bash
git clone --depth=1 "$REPO_URL" "/tmp/claude-sandbox-detect-$$"
DETECT_DIR="/tmp/claude-sandbox-detect-$$"
```
If `REPO_URL` is a local path or the current directory was used, set
`DETECT_DIR` to that path. Do not re-clone.

Check for these files to detect languages (accumulate into `DETECTED_LANGS`):

| File(s) | Language token |
|---------|---------------|
| `pyproject.toml`, `requirements.txt`, `setup.py` | `python` |
| `package.json`, `tsconfig.json` | `node` |
| `*.csproj`, `*.sln` | `dotnet` |
| `go.mod` | `go` |
| `Cargo.toml` | `rust` |

If Phase 3 created `DETECT_DIR` by cloning (never a user-supplied local
path), remove it once detection is done:
```bash
rm -rf "$DETECT_DIR"
```

Report detected languages:
```
Detected languages: node python
```

If no languages are detected, `DETECTED_LANGS` is empty and only the base
layer will be used.

## Phase 4 — Assemble Dockerfile

```bash
SESSION_NAME="${SESSION_NAME:-sandbox}"
DOCKERFILE="/tmp/claude-sandbox-${SESSION_NAME}.dockerfile"
cat ~/.claude/templates/Dockerfile.base > "$DOCKERFILE"
for lang in $DETECTED_LANGS; do
  if [[ -f ~/.claude/templates/Dockerfile.$lang ]]; then
    cat ~/.claude/templates/Dockerfile.$lang >> "$DOCKERFILE"
  fi
done
echo "Assembled Dockerfile with layers: base $(echo $DETECTED_LANGS | tr ' ' ',')"
```

If `~/.claude/templates/Dockerfile.base` does not exist, stop:
```
Missing template: ~/.claude/templates/Dockerfile.base
The sandbox requires this base template to build the container image.
```

### Stage the minimal `.claude` profile

Before Phase 5's `docker build`, assemble a narrow profile directory. Do
not mount `$HOME/.claude` (or any subpath containing `projects/`) into the
container — session transcripts and the full skills/agents fleet must
never enter it:

```bash
PROFILE_DIR="/tmp/claude-sandbox-profile-${SESSION_NAME}"
rm -rf "$PROFILE_DIR"
mkdir -p "$PROFILE_DIR"
cp ~/.claude/CLAUDE.md "$PROFILE_DIR/CLAUDE.md"
cp -R ~/.claude/rules "$PROFILE_DIR/rules"
mkdir -p "$PROFILE_DIR/hooks"
if command -v rsync >/dev/null 2>&1; then
  rsync -a --exclude '.venv' --exclude '__pycache__' ~/.claude/hooks/ "$PROFILE_DIR/hooks/"
else
  cp -R ~/.claude/hooks/. "$PROFILE_DIR/hooks/"
  rm -rf "$PROFILE_DIR/hooks/.venv"
fi
cp -R ~/.claude/templates "$PROFILE_DIR/templates"
jq '{hooks: .hooks}' ~/.claude/settings.json > "$PROFILE_DIR/settings.json"
echo "Staged minimal profile at $PROFILE_DIR"
```

The staged directory contains exactly `CLAUDE.md`, `rules/`, `hooks/`,
`templates/`, and `settings.json` (hooks wiring only — no
`additionalDirectories`, no autonomous-mode permission grants). It
excludes `agents/`, `skills/`, `docs/`, `plans/`, `.agent-notes/`,
`logs/`, and `projects/`. Phase 7 mounts `$PROFILE_DIR`, not
`$HOME/.claude`.

## Phase 5 — Build image

```bash
docker build \
  -f "$DOCKERFILE" \
  -t "claude-sandbox-${SESSION_NAME}" \
  ~/.claude
```

The build context is `~/.claude/` so that `COPY templates/container-entrypoint.sh
/entrypoint.sh` (and any other template-relative COPY instructions) resolve
correctly.

If the build fails, stop immediately and print the full Docker error output. Do
not proceed to later phases.

## Phase 6 — Create or reuse volumes

```bash
docker volume create "claude-sandbox-${SESSION_NAME}" 2>/dev/null || true
docker volume create "claude-sandbox-${SESSION_NAME}-meta" 2>/dev/null || true
echo "Volumes ready: claude-sandbox-${SESSION_NAME}, claude-sandbox-${SESSION_NAME}-meta"
```

The `2>/dev/null || true` pattern means an already-existing volume is silently
reused — this is the resumability mechanism. Do not delete existing volumes.

## Phase 7 — Run container

Build the optional Atlassian/Jira arguments first. Only include them when
`JIRA_TICKET` is set — never pass an empty-valued `-e` flag for any of the
3 Atlassian vars or for `JIRA_TICKET` itself:

```bash
JIRA_ARGS=()
if [[ -n "${JIRA_TICKET:-}" ]]; then
  JIRA_ARGS=(
    -e ATLASSIAN_API_TOKEN
    -e ATLASSIAN_EMAIL
    -e ATLASSIAN_BASE_URL
    -e "JIRA_TICKET=$JIRA_TICKET"
  )
fi
```

Export every secret in the same shell, then pass it to docker by name only
(`-e NAME`, no value) so the value never appears in `ps` or `docker inspect`
command lines. Non-secret values may keep `NAME=value`. Print the `docker
run` command with secrets redacted (`***`), then execute it. The mission may
run 1-4 hours, longer than the Bash tool's 10-minute cap, so start the
container detached and await it from a background call. Omit `--rm`: the
container is removed explicitly after `docker wait` (race-free). The
command shape:

```bash
export GITHUB_ORG_TOKEN ANTHROPIC_API_KEY AWS_ACCESS_KEY_ID \
  AWS_SECRET_ACCESS_KEY AWS_DEFAULT_REGION
docker run -d \
  --name "claude-sandbox-run-${SESSION_NAME}" \
  --memory=4g --cpus=2 --cap-drop ALL \
  -e REPO_URL="$REPO_URL" \
  -e TASK_PROMPT="$TASK_PROMPT" \
  -e GITHUB_ORG_TOKEN \
  -e ANTHROPIC_API_KEY \
  -e AWS_ACCESS_KEY_ID \
  -e AWS_SECRET_ACCESS_KEY \
  -e AWS_DEFAULT_REGION \
  "${JIRA_ARGS[@]}" \
  --mount type=bind,source="$PROFILE_DIR",target=/home/sandbox/.claude,readonly \
  --mount type=volume,source="claude-sandbox-${SESSION_NAME}",target=/workspace \
  --mount type=volume,source="claude-sandbox-${SESSION_NAME}-meta",target=/workspace-meta \
  "claude-sandbox-${SESSION_NAME}"
```

Tell the user the mission may run 1-4 hours. Then run the wait in a separate
Bash call with `run_in_background`, which yields the exit code on completion:

```bash
EXIT_CODE=$(docker wait "claude-sandbox-run-${SESSION_NAME}")
docker rm "claude-sandbox-run-${SESSION_NAME}" >/dev/null
echo "EXIT_CODE=$EXIT_CODE"
```

Use `docker logs -f "claude-sandbox-run-${SESSION_NAME}"` for progress.

## Phase 8 — Report

Based on `EXIT_CODE`:

- **Exit 0:**
  ```
  Sandbox completed successfully.
  ```

- **Non-zero:**
  ```
  Sandbox failed (exit $EXIT_CODE). Check /workspace-meta volume for sandbox.log.
  ```
  Retrieve the last 50 lines of the log for inline display:
  ```bash
  docker run --rm \
    -v "claude-sandbox-${SESSION_NAME}-meta":/m \
    alpine \
    tail -n 50 /m/sandbox.log 2>/dev/null || echo "(sandbox.log not found)"
  ```

## Notes

- Re-run `/sandbox session-name` to resume an interrupted session — the named
  volume preserves workspace state.
- To start fresh: `docker volume rm claude-sandbox-SESSION_NAME`
- Full log: `docker run --rm -v claude-sandbox-SESSION_NAME-meta:/m alpine cat /m/sandbox.log`
- To stop a running sandbox: `docker kill claude-sandbox-run-SESSION_NAME`
  (the container is named `claude-sandbox-run-${SESSION_NAME}` per Phase 7).
- Secrets are never written to disk or baked into the image — they are injected
  at `docker run` time only.
- Consider setting `sandbox.credentials` in the sandboxed run's settings.json
  (Claude Code v2.1.187+): it blocks the agent from reading credential files,
  reinforcing security.md's secret-handling stance. Injected env-var secrets stay
  available; on-disk credential files (e.g. `~/.aws/credentials`, `~/.claude.json`)
  become unreadable — defense-in-depth for `--dangerously-skip-permissions` runs.
  Verify the exact key name/shape against `code.claude.com/docs/en/settings`
  before wiring it, since this skill mounts a staged profile directory (not
  `~/.claude/` directly) read-only.
- Network egress from the container is not restricted by this skill (no
  allowlist, no network policy).
- The in-container `claude` command is built in `templates/container-entrypoint.sh`,
  not here: the model comes from the container's settings. To cap spend, add
  `--max-budget-usd <amount>` (a `claude` CLI flag) to that entrypoint command.

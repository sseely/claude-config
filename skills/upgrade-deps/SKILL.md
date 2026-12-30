---
name: upgrade-deps
description: >
  Audit and upgrade all dependencies in a project. Detects languages
  and frameworks, runs parallel research and security agents, spins up
  the appropriate language-pro agents for changes, then runs an
  iterative review loop until the code-reviewer approves or 4
  iterations are exhausted. For complex upgrades (breaking changes or
  multiple languages), integrates with /plan-mission to generate a
  mission brief instead of executing directly.
disable-model-invocation: false
---

# Upgrade Dependencies

Model routing: Sonnet for implementation and verification; Opus only for explicit architectural decisions.

Audit and upgrade all dependencies for the current project.

**Input:** `$ARGUMENTS` — optional scope. If empty, upgrades all
dependencies. If provided, treats as a package name or glob
(e.g. `django`, `@angular/*`) and scopes to matching packages only.

`SCOPE = $ARGUMENTS or "all"` — threaded into the Phase 2 and Phase 4
prompts and the Phase 6 changed-files list.

## Phase 0 — Resume check

Before doing anything else, check whether `.upgrade-deps-progress.md` exists
in the working directory.

**If it exists:**
1. Read it.
2. Compare its `repo_root` line to `git rev-parse --show-toplevel`. If it
   differs or is missing, the file came from another project or an older
   version of this skill: print `Discarding stale progress file`, delete
   it, and continue to Phase 1 as a fresh run.
3. Print the `started` date and the checked items, then ask: "Resume from
   [first unchecked item], or start over?" On "start over", delete the
   file and continue to Phase 1.
4. Find the first phase entry that is still `[ ]` (unchecked).
5. If a phase is marked `[x]`, its output (e.g. detected languages, research
   findings) should be recorded in the file under `## Saved State` — extract
   and use those values instead of re-running that phase.
6. Print: `Resuming from [phase name].`
7. Jump directly to the first unchecked phase.

**If it does not exist:** continue to Phase 0.5 as normal.

## Phase 0.5 — Safety net

Runs before any manifest is written.

1. Require a clean working tree: `git status --porcelain` must be empty.
   If not, stop, list the dirty paths, and ask the user to commit or stash
   — no manifest is touched.
2. Create a branch: `git switch -c chore/upgrade-deps-<YYYYMMDD>`. Skip
   with a note if already on a non-default `chore/*` branch.
3. Record `branch` and `base_sha` (`git rev-parse HEAD`) in `## Saved
   State` of the progress file (written in Phase 1; hold the values until
   then). `- [x] phase-0-5-safety-net` is set in the template there.

Revert path used by every STOP below: print `git diff --stat` and
`Revert: git switch - && git branch -D <branch>` (or `git restore .` when
no branch was made).

---

## Phase 1 — Detect project languages and frameworks

Scan the project root and `src/` for manifest files and key
indicators. Build a roster of detected languages.

### Monorepos and multiple manifests

If multiple manifests are found, build the full roster — all detected
languages get an agent, one agent per language, each with a write-set
disjoint from the others (see `parallelism.md`).

If a workspace layout is detected (`pnpm-workspace.yaml`, `lerna.json`,
`nx.json`, or a `workspaces` field in the root `package.json`), check for
incompatible shared dependency versions across packages
(`pnpm ls --recursive --json 2>/dev/null | jq '[.[] | {name, version}]'`
or equivalent). If two packages need incompatible versions of one
dependency, pin it at the root `package.json` with a version satisfying
both and record it in the PR description ("Pinned <package>@<version> at
root to resolve cross-workspace conflict between <pkg-a>@<req-a> and
<pkg-b>@<req-b>"). If no compatible version exists, flag the conflict and
stop; do not auto-resolve.

| Signal | Agent |
|--------|-------|
| `pyproject.toml` / `requirements.txt` / `setup.py` | `python-pro` |
| `package.json` + `tsconfig.json` | `typescript-pro` (TS5→TS6) |
| `package.json` (no tsconfig) | `javascript-pro` |
| `package.json` + `next` | `nextjs-developer` |
| `package.json` + `react` (no Next) | `react-specialist` |
| `package.json` + `vue` | `vue-expert` |
| `package.json` + `@angular/core` | `angular-architect` |
| `*.csproj` / `*.sln` (.NET 5+) | `csharp-developer` |
| `*.csproj` (.NET Framework 4.x) | `dotnet-framework-4.8-expert` |
| `pom.xml` + Spring Boot | `spring-boot-engineer` |
| `pom.xml` / `build.gradle` (no Spring) | `java-architect` |
| `build.gradle.kts` + Kotlin | `kotlin-specialist` |
| `Cargo.toml` | `rust-engineer` |
| `go.mod` | `golang-pro` |
| `Gemfile` + `rails` | `rails-expert` |
| `Gemfile` (no Rails) | `ruby-specialist` |
| `composer.json` + Laravel | `laravel-specialist` |
| `composer.json` (no Laravel) | `php-pro` |
| `Package.swift` | `swift-expert` |

Announce: "Detected languages: [list]. Agents: [list]."

Write `.upgrade-deps-progress.md` (or update it if it exists):

```
# Upgrade-Deps Progress
repo_root: <output of git rev-parse --show-toplevel>
started: <ISO 8601 timestamp>

## Phases
- [x] phase-0-5-safety-net
- [x] phase-1-detect-languages
- [ ] phase-1b-ts-migration-scan
- [ ] phase-2-research
- [ ] phase-3-scope-evaluation
- [ ] phase-3b-ts-migration-execution
- [ ] phase-4-build-prompts
- [ ] phase-5-execute-agents
- [ ] phase-6-review-loop
- [ ] phase-7-summary

## Saved State
detected_languages: <comma-separated list>
branch: <branch recorded in Phase 0.5, or "none">
base_sha: <HEAD sha recorded in Phase 0.5>
```

If Phase 1B does not apply (no TypeScript detected), mark `- [x] phase-1b-ts-migration-scan` immediately.
If Phase 3B does not apply, mark `- [x] phase-3b-ts-migration-execution` immediately.

## Phase 1B — TypeScript migration scan (conditional)

If TypeScript is detected and its major version is below 6, read
`references/ts6-migration.md` and run its `typescript-pro` prompt;
otherwise skip this phase.

On success, mark `- [x] phase-1b-ts-migration-scan` in `.upgrade-deps-progress.md`.
If Phase 1B was skipped (no TypeScript), it was already marked above.

## Phase 2 — Research (parallel)

Run `dependency-manager` and `security-auditor` in parallel.

Prompt template (one per agent, self-contained per `parallelism.md`):

```
Context: [project name, detected stack, manifest and lockfile paths]
Task: [role line below]
Scope: {SCOPE} — audit only matching packages
Read-set: manifests + lockfiles
Write-set: none
Output: [schema below]
Return only the structured result — no preamble, no trailing summary.
```

**dependency-manager** — Task: audit all deps: current vs latest version,
change type (patch/minor/major), breaking changes, affected files.
Output schema: table `Package | Current | Latest | Change Type | Breaking | Files | Notes`

**security-auditor** — Task: review upgrades for CVEs in current and
target versions, downgrades, new transitive deps. Output schema: one
line per finding `Severity (Critical/High/Medium/Low) | Package | Version | CVE/Issue | Action`.

Wait for both agents to complete before proceeding.

On success, append the dependency and security findings tables to `.upgrade-deps-progress.md`:

```
## Phase 2 Findings
### Dependency audit
<dependency table>

### Security findings
<security findings>
```

Then mark `- [x] phase-2-research` in `.upgrade-deps-progress.md`.

## Phase 3 — Scope evaluation

Evaluate complexity based on research findings:

**Execute directly** (proceed to Phase 4) when ALL of:
- Only 1 language detected
- No major version bumps flagged
- No breaking changes requiring code edits
- No Critical/High security findings requiring immediate action

**Generate a mission brief** (hand off to `/plan-mission`) when ANY of:
- 2+ languages detected
- Any major version bump with breaking changes
- Critical security findings requiring coordinated fixes across languages
- Security-auditor flagged systemic issues

For mission-brief mode: pass the dependency-manager and
security-auditor findings to `/plan-mission` as the feature
description, starting with `#<N>` if the upgrade was requested in a GitHub
issue. `/plan-mission` proposes the tracking issues. The mission brief will
structure the upgrade as batched tasks per language, with the review loop as the final batch.
Tell the user:

> "This upgrade is complex ([reason]). Generating a mission brief
> via /plan-mission for structured execution."

Then delete `.upgrade-deps-progress.md` (the mission brief carries the
state; a leftover file would make the next run resume an abandoned path),
and delete the empty branch from Phase 0.5 (no manifest was touched):
`git switch - && git branch -D <branch>`; skip this if no branch was made.
Tell the user both were deleted, and stop — plan-mission takes over.

On success (direct-execution path), mark `- [x] phase-3-scope-evaluation` in `.upgrade-deps-progress.md`.

## Phase 3B — TypeScript migration execution (conditional)

If Phase 1B found TS5 patterns, execute fixes before the general
dependency upgrade:

1. If any findings are marked auto-fixable, run `npx ts5to6` first
   to handle `baseUrl` and `rootDir` adjustments automatically.
2. Run `typescript-pro` with the remaining findings:

```
Context: [project name, stack, tsconfig path(s)]
Task: Apply TS6-forward fixes for the following TS5 patterns:
  [findings table from Phase 1B, excluding auto-fixed items]

For each finding:
  1. Apply the replacement shown in the scan results
  2. Update tsconfig to TS7-forward defaults (see your agent instructions)
  3. Verify the build still passes after each change
  4. Run tests and fix any failures caused by the migration

Additional:
  - Add --stableTypeOrdering to the test script in CI config if
    present (package.json scripts, GitHub Actions, etc.)
  - Do NOT upgrade package versions — that happens in Phase 5.
    This phase is tsconfig + source pattern migration only.

Write-set: tsconfig*.json, source files listed in findings
Read-set: [manifest files, source files]
Quality bar: tsc --noEmit must pass. All tests must pass.
```

3. If `typescript-pro` reports failures it cannot fix, STOP: print
   `git diff --stat` and the revert command (see Phase 0.5), present
   the findings to the user, and wait.

On success, mark `- [x] phase-3b-ts-migration-execution` in `.upgrade-deps-progress.md`.

## Phase 4 — Build language agent prompts

For each language agent in the roster, construct a self-contained
prompt:

```
Context:
  Project: [name and brief description]
  Stack: [full detected stack]
  Your scope: [language/framework] files only

Dependency findings (your packages only):
  [filtered table from dependency-manager for this language]

Security findings (your packages only):
  [filtered list from security-auditor for this language]

TS migration status (TypeScript only):
  [summary of Phase 3B changes if applicable — tsconfig defaults
   already updated, source patterns already migrated. This phase
   handles package version bumps only.]

Task:
  1. Update the manifest file(s) for your language to the latest
     stable versions identified in the findings
  2. Apply any code changes required by breaking changes (see your
     Upgrade & Migration guidance)
  3. Run your post-upgrade commands (listed in your Upgrade &
     Migration section)
  4. Fix any test or build failures introduced by the upgrade
  5. Do NOT touch files owned by other language agents

Scope: {SCOPE} — do not change packages outside scope
Write-set: [manifest file(s) and source files for this language only]
Read-set: [manifest files, lockfiles, source files that import upgraded packages]

Quality bar: run build and tests and report the results; the
orchestrator re-verifies them.
Report: list every package changed (old → new version) and any
code changes made, with file:line references.
```

**File ownership rule:** if a file is referenced by multiple language
agents (e.g. a shared config importing both Python and TS packages),
assign it to the agent whose language *defines* the dependency. Flag
shared-boundary files explicitly in both prompts.

On success, mark `- [x] phase-4-build-prompts` in `.upgrade-deps-progress.md`.

## Phase 5 — Execute language agents (parallel)

Launch all language agents in parallel. Each owns its file set
exclusively.

Wait for all to complete. Collect their reports (packages changed,
code changes made, test results). Agent test results are self-reports.

If any agent reports test failures it could not fix, STOP: print
`git diff --stat` and the revert command (see Phase 0.5), report to the
user, and wait.

**Orchestrator re-verification:** once all agents finish, run the
project's build and test commands yourself, once (discover them from
`package.json` scripts, `Makefile`, or the language default, e.g.
`cargo test`, `go test ./...`, `pytest`, `dotnet test`). Record the
commands and pass/fail in `## Saved State` (`verify: <cmds> -> pass|fail`).
On a red result, return the failure output to the responsible language
agent(s) for a fix and re-run the commands; do not start Phase 6 until
green. If it stays red after one fix round, STOP with `git diff --stat`
and the revert command.

On success, mark `- [x] phase-5-execute-agents` in `.upgrade-deps-progress.md`.

## Phase 6 — Review loop

Run `code-reviewer` with a prompt scoped to the changed files:

```
Context: Dependency upgrade review, iteration [N] of 4
Scope: {SCOPE}
Changed files: [diff vs. base_sha (Saved State), filtered to SCOPE]
Prior review findings: [findings from iteration N-1, if any]

Task: Review the dependency upgrades and any associated code changes.
Focus on:
  - Breaking change handling: are deprecated APIs fully replaced
    (no partial migrations, no old import paths remaining)?
  - Do tests cover the changed behavior?
  - Any new magic strings/literals introduced by version changes?
  - Any `any` casts or type suppressions added to silence upgrade errors?
  - Lockfile regenerated and consistent with the manifest (uncommitted is expected)

Output: APPROVE or a list of required changes with file:line.
Mark each finding as NEW or RECURRING (appeared in a prior iteration).
If a RECURRING finding has appeared 3+ times without resolution, stop and report it.
```

**Loop logic:**
- If `code-reviewer` outputs APPROVE → done, proceed to Phase 7
- If findings exist:
  - Extract the list of required changes
  - Pass them back to the relevant language agent(s) for fixes
  - Re-run `code-reviewer` (increment N)
- After 4 iterations without APPROVE:
  - Identify any RECURRING findings (same issue appeared 3+ times)
  - Present to user: "The following items could not be resolved after
    4 iterations. Please advise: [list with file:line and description]"
  - Print `git diff --stat` and the revert command (see Phase 0.5)
  - Stop and wait for user input

On APPROVE, mark `- [x] phase-6-review-loop` in `.upgrade-deps-progress.md`.

## Phase 7 — Summary

Report:
- Total packages upgraded (by language)
- Breaking changes handled (list)
- Security issues resolved (list)
- Iterations needed for review approval
- Any packages intentionally left at current version and why
- Suggestions: the Phase 1B CI suggestion (`tsgo --noEmit`,
  `--stableTypeOrdering`) when it applied

Suggest one logical commit per ecosystem or major-version group (per
`rules/commits.md` and `rules/pr-workflow.md`), e.g.:
```
chore(deps): bump <group> to <version>

[why: breaking changes handled, CVEs fixed]

[Refs: #<N>, if a GitHub issue asked for the upgrade]
```

On success, mark `- [x] phase-7-summary` in `.upgrade-deps-progress.md`.

---

## Cleanup

After the final summary is printed, delete `.upgrade-deps-progress.md`. It is a
crash-recovery checkpoint, not a record of the run: left behind, the next
invocation of this skill in this project would offer to resume into a
finished run. Do not commit it.

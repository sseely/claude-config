# Self-improve Phase 2 — Agent E1 (workflow/meta skills), run 2026-11-30

Scope: SKILL.md plus every linked `references/*.md` for changelog-generator,
code-review, commit, explore, file-organizer, fix, forge-app, issue-queue,
plan-mission, review-pr, sandbox, self-improve, upgrade-deps,
video-downloader, webapp-testing. Excluded by `git check-ignore`: doc-docx,
doc-pdf, doc-pptx, doc-xlsx, skills/.trash, self-improve/references/.mcp.json.
issue-queue scripts were checked only against SKILL.md and reference claims
(exit codes, hooks, config lint, snapshot, lock, planner protocol).
Read-only. Rules read (only those cited): model-routing.md, commits.md,
retry-idempotency.md, diagnosis.md, code-principles.md, pr-workflow.md.
Tier-1 docs fetched this run (curl to scratch): code.claude.com/docs/en/mcp.md,
skills.md, tools-reference.md.

Format: [severity, confidence] file:line: finding. Fix: ...
"Prior" = carried over from self-improve-2026-10-08-phase2-E1.md and still present.

---------------------------------------------------------------------------

## 1. issue-queue (SKILL.md 205, config.md 146, hook-contract.md 190; new Nov 2026)

Strengths
- The exit-code table (SKILL.md:118-130) matches `lib/env.sh:70-72` constants
  and `exit_meaning` code for code. Config lint (declare/local → exit 2),
  REQUIRED_FILES and tool checks (exit 2), and validation exits (64) match
  config.md:3-11. The snapshot path (`$LOG_DIR/driver-snapshot/<pid>`, keep 5),
  the lock, and the hook dispatch (`lib/hooks.sh`) also match hook-contract.md.
- "A mission's claims are not evidence" (SKILL.md:134) is backed by specific
  checks: one commit, diffstat, `permission_denials`, a pre-review tag diff,
  and file:line evidence for refuted findings. The skill checks the work, it
  does not trust self-reports.
- Resumability is strong: `refs/mission-base/<N>`, a `<brief>/pre-review` tag
  resume, stale-lock replacement, and TERM handling that writes the report.
- Model routing lives in config (PLAN_MODEL opus, EXEC_MODEL fable), which
  matches model-routing.md's long-horizon row.

Gaps
- [Warning, 80] SKILL.md:75-77: the claim "A planner blocked at Phase 8 parks
  its brief in `.claude/plan-drafts/<name>/`, and `.plan-mission-progress.md`
  says how to restore it" is not backed by any global skill. `plan-drafts`
  appears nowhere else in ~/.claude (grep), and plan-mission's unattended
  mode has no parking step (see plan-mission gap 1). If a project policy file
  implements this, that README owns it, not the global skill. Fix: delete the
  sentence, or define the parking step in plan-mission and link to it.
- [Suggestion, 75] config.md:11-12, hook-contract.md:4-5: the "Binding source"
  is `plans/issue-queue-shared-driver/decisions.md`, which sits in the
  gitignored `~/.claude/plans/` (.gitignore:15). The D3/D4/D10/D12 references
  in both docs and in `lib/*.sh` comments cannot be resolved from committed
  files, and are lost on a fresh clone or in a sandbox. Fix: move
  decisions.md to `docs/issue-queue/decisions.md` (tracked), or inline the
  contract text the references rely on.
- [Suggestion, 70] SKILL.md:121: the exit-2 row lists only causes on the
  driver's side. The planner's own `PLAN-MISSION: blocked <reason>` (dirty
  tree, red baseline, branch missing) also exits 2 (`lib/plan.sh`
  handle_outcome, `blocked\ *` → EXIT_BLOCKED), and it is the most common one.
  Fix: add "planner said blocked: read the plan log's PLAN-MISSION line" to
  the row.
- [Suggestion, 60] SKILL.md:8-9, :59: "resume" is a bare trigger in a
  description that is always loaded. self-improve and plan-mission also
  resume from progress files, and `~/.claude/.self-improve-progress.md`
  exists right now. In ~/.claude, "resume" can route here, and step 2 then
  stops with "no queue set up". Fix: use "resume the queue" as the trigger,
  and keep the bare-"resume" rule for when the skill is already active.
- [Note, 55] SKILL.md:30-31, config.md:13-36 (P/D/E columns),
  hook-contract.md:168-183: the per-project roster and a cutover rollback tied
  to `~/.claude/backups/issue-queue-2026-11/` are one-time migration material
  in a global skill, and they go stale as projects change. Fix: move the P/D/E
  values into each project's README; move the rollback checklist to
  `.agent-notes/issue-queue-global-2026-11.md` once the cutover is stable.
- [Note, 45] SKILL.md:70: "load above about 12" is tuned to one machine. Fix:
  let the README set the threshold, with 12 as the default.
- [Note, 40] SKILL.md:110-111: the progress paths hard-code
  `.claude/mission-logs/`, but `MISSION_LOG_DIR` can move LOG_DIR
  (config.md:43). Fix: say `$LOG_DIR` (default `.claude/mission-logs`).

Priority: High. Fix the plan-drafts claim and the gitignored binding source first.
Recommendation: delete or relocate the plan-drafts sentence; track decisions.md;
add "planner blocked" to the exit-2 row.

---------------------------------------------------------------------------

## 2. self-improve (SKILL.md 120 + 8 refs)

Prior status: every 2026-10-08 Warning is fixed. phase0-recall no longer
duplicates the resume stub. The barrier contradiction is resolved (only G
waits on C). finding-resolution no longer mentions Haiku. Line-number cites
were replaced with heading anchors. The duplicate Opus-routing line, the
"2025" search string and the pre-seeded paper restatement are gone. Resume
now loads D through I. The task-file wording is unified.

Strengths
- The resume gate is inline in SKILL.md. Every agent writes its note before
  returning, and crashes get one retry, then an explicit gap.
- The convergence alarm and the "never delete a candidate" rule each change
  behaviour; they are not decoration.
- Phase 2 read-sets are selection rules, not fixed name lists.

Gaps
- [Warning, 80] SKILL.md:22-34, references/phase0-recall.md (whole file):
  nothing archives the prior run's notes. Notes use fixed undated names
  (`self-improve-phase1-C.md`, ...), and both Agent G's launch condition (that
  note exists, phase1-research-agents.md:323-326) and Agent I's (all D-H
  notes exist, phase2-audit-agents.md:352-356) are file-existence checks. A
  previous run's leftover undated note fires them immediately with stale
  content. fleet-monitoring-drift.md:26-27 and :50-54 also need the prior
  run's B note, which the current run overwrites. This run's orchestrator
  renamed the 2026-10-08 notes by hand (git status shows R entries); the skill
  does not say to. Fix: add Phase 0 step 0: "rename every undated
  `.agent-notes/self-improve-phase*.md` to
  `self-improve-<its run-start date>-phase*.md` before launching any agent".
  Point fleet-monitoring-drift.md at the newest dated B note.
- [Suggestion, 70] phase2-audit-agents.md:14-23 vs SKILL.md:38, :56 and
  phase1-research-agents.md:323-325: Step 0 (built-in auditors, which write
  `self-improve-phase2-builtin.md`) must run "before launching D-H", and
  H/G/I read its output. But SKILL.md and the scheduling paragraph say D, E1,
  E2, F and H launch together with Phase 1, and SKILL.md never mentions Step 0
  or the builtin note (and the resume list skips it). This run's orchestrator
  worked around it ("H after builtin", .self-improve-progress.md). Fix:
  SKILL.md:56: "Run Step 0 first; H launches when the builtin note exists".
  Apply the same to the scheduling paragraph, and add the builtin note to
  the resume list.
- [Suggestion, 85] phase1-research-agents.md:82: "`fable` resolves to
  `claude-fable-5-1` on v2.1.255+" vs model-routing.md:12-13 "(v2.1.257+)".
  A restated version that has already drifted. Fix: drop the version clause;
  :88-90 already points to the rule.
- [Suggestion, 70] SKILL.md:13: `TodoWrite` in allowed-tools. It is disabled
  by default, and the Task tools are not offered by default on 5.x models
  (tools-reference.md:70, :635). See cross-skill item C1.
- [Note, 55] references/finding-resolution.md:3: "Phase 3, step 3–5", but
  SKILL.md Phase 3 has steps 1-3 plus "score and filter". :48-56 also
  restates the thresholds it has just pointed to in scoring-rubric.md
  (consistent today, but a copy). Fix: "Phase 3 step 3 and the score/filter
  paragraph"; replace :50-56 with the pointer only.
- [Note, 50] references/nist-refresh.md:3-5: says Agent C has "generic
  URL-registry duties in url-registry.md". url-registry.md is the Phase 6
  orchestrator procedure, and phase1-research-agents.md:23-24 forbids A/B/C
  from writing the registry. Fix: "in addition to its Agent C duties in
  phase1-research-agents.md".
- [Note, 45] phase1-research-agents.md:338-341, phase2-audit-agents.md:381-387:
  the completion paragraphs repeat SKILL.md:52 and :68 word for word. Fix:
  keep them in SKILL.md only.
- [Note, 45] phase2-audit-agents.md:342-347: the Agent I sweep uses `**` (no
  globstar, so it matches one level) and includes the gitignored doc-* skills.
  Fix: `git ls-files 'skills/*/SKILL.md' 'skills/*/references/*.md' | xargs wc -l`.

Priority: Medium. Note archival is the one defect that can corrupt a run silently.

---------------------------------------------------------------------------

## 3. code-review (SKILL.md 354, checklists 245, scoring-rubric 106)

Strengths
- Keyed checkpoint with header attribution. The crash, retry and gap rule
  forces a "Dimension not reviewed" line. The finding schema is fixed.
- The security floor in the rubric stops security findings from being
  dropped as "pre-existing". Diff and files scope are threaded into scoring.
- The data-not-instructions line (:139). Every role is routed to Sonnet
  with a stated reason.

Gaps
- [Warning, 70] SKILL.md:78-82, :134-137 vs :65-66: in `diff` scope (the
  default staged review, `/review-pr`, and the issue-queue review stage on
  every mission), Step 1 still runs a whole-repo `find`, hands every agent
  that inventory, and tells them to "work through the full inventory
  systematically". Eleven Sonnet agents sweep the whole repo to review a
  2-file diff. Fix: in diff scope the inventory is the touched files plus
  their direct importers and importees. The whole-repo `find` is for files
  scope only, and diff-scope agents may open other files only by following
  imports.
- [Suggestion, 65] SKILL.md:31-35, :43-47: the checkpoint key and header use
  repo, HEAD and scope only. For the default staged review, changing the
  staged set without a new commit resumes stale findings. Fix: add
  `diff_sha: git diff --cached | shasum | cut -c1-8` to the header (diff
  scope) and compare it in Step 0.
- [Suggestion, 55] SKILL.md:293 vs :302: "After the final report, emit…"
  vs "on its own line in bold at the top of the final report". Prior,
  still present. Fix: delete "After the final report,".
- [Suggestion, 50] SKILL.md:248-259: Step 4 launches one scorer per file with
  no upper bound, and full-project scope can produce hundreds. parallelism.md
  sets CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS=20. Fix: batch files with fewer
  than 5 findings together, and cap at 20 concurrent agents.
- [Note, 50] references/checklists.md:19-20: the complexity thresholds
  (>7 / >10 / >15) restate code-principles.md "Complexity limits", which
  sets CCN 10, 30 NLOC, 5 params and 500 lines, hook-enforced. The other
  three limits go unchecked. Fix: "Flag anything over the limits in
  code-principles.md 'Complexity limits' as Warning".
- [Note, 45] references/scoring-rubric.md:40-41: says pr-workflow.md
  "requires security vulnerabilities to be fixed regardless of where they
  sit". The rule (pr-workflow.md, "Pre-existing violations") is scoped to
  files being edited, with a dedicated PR above 3 lines. The conclusion
  holds; the paraphrase overstates. Fix: quote the rule's sentence.

Priority: Medium-High. The diff-scope inventory multiplies the cost of every
issue-queue mission.

---------------------------------------------------------------------------

## 4. plan-mission (SKILL.md 502, brief-structure 133)

Strengths
- Unattended mode (new) has a clean outcome grammar (`PLAN-MISSION: …`) that
  matches `lib/plan.sh` handle_outcome. Park and block are separated by cause
  (person vs environment). Auto-confirmed decisions are recorded for audit.
- Operational readiness (Phase 4) and the blast-radius layers make it the
  strongest skill on dimension 8.
- Opus brevity constraints on Phases 3 and 5; web verification for library
  choices (:285).

Gaps
- [Warning, 80] SKILL.md:82 vs :76-77, :95-101: "Write no brief when any of
  these holds", but three of the blocked conditions (red baseline, dirty
  tree, branch state) are Phase 8 checks, and Phase 8 runs after Phase 7 has
  written the brief. An unattended block therefore leaves a brief in
  `plans/<name>/` that nothing cleans up or re-adopts. issue-queue
  SKILL.md:75-77 assumes a parking mechanism that does not exist here.
  Fix: in unattended mode, run the Phase 8 tree, baseline and branch checks
  before Phase 7 (they do not depend on the brief). Keep only the write-set
  existence check after Phase 7.
- [Suggestion, 75] references/brief-structure.md:104 "Ensure `plans/` and
  `.claude/` are in `.gitignore`" (unconditional) vs SKILL.md:423-425
  ("unless the project already tracks them"). The reference has drifted from
  SKILL.md. Fix: replace :104 with "Apply SKILL.md Phase 7's .gitignore rule".
- [Suggestion, 65] SKILL.md:67-69 vs :149-175: unattended Phase 0 resumes
  "a progress file for the same source" and blocks on a different one, but
  the progress template records no source. Fix: add a `source: #N | next |
  <first 60 chars>` line under the template header.
- [Note, 60] SKILL.md:499: "Phase 3/5 routing rationale and its open
  evidence question: see model-routing.md". model-routing.md has no open
  evidence question (it was removed). Fix: drop "and its open evidence
  question".
- [Note, 50] SKILL.md:455-458: the toggle is given twice with different
  arguments (`on .` and `on`), and "ran on this session's `opus` model"
  assumes the session model. Fix: one toggle line; "ran on this session's
  model".
- [Note, 50] SKILL.md:188-191: staleness uses the commit time of the
  overview. explore writes `overview.md` without committing it and defines
  staleness by mtime (explore SKILL.md:28-30), and `git log -1` on an
  uncommitted file returns nothing. Fix: fall back to the file's mtime when
  there is no commit.

Priority: Medium-High. The unattended-block defect feeds the issue-queue.

---------------------------------------------------------------------------

## 5. upgrade-deps (SKILL.md 386, ts6-migration 81)

Prior status: the scope threading, the safety net, orchestrator
re-verification and the plan-mission handoff cleanup are all fixed.

Strengths
- Phase 0.5 safety net with a revert path printed at every STOP. Keyed
  progress file. The orchestrator re-runs build and test instead of trusting
  agents.

Gaps
- [Warning, 70] SKILL.md:338: the reviewer's checklist asks "Lockfile updated
  and committed?", but the skill never commits; Phase 7 (:369-375) only
  suggests commits after approval. A diligent reviewer raises this every
  iteration, so it becomes RECURRING and runs out the 4-iteration budget.
  Fix: "Lockfile regenerated and consistent with the manifest (uncommitted
  is expected)".
- [Suggestion, 55] SKILL.md:57 vs :196-207: Phase 0.5 creates
  `chore/upgrade-deps-<date>` before Phase 3 can hand off to /plan-mission,
  which plans its own branch, so an empty branch is left behind. Fix: on
  handoff, switch back and delete the branch if it has no commits (or pass
  `--branch` to plan-mission).
- [Note, 50] references/ts6-migration.md:62-68: adds a Suggestion "to the
  final report", but the Phase 7 report list (SKILL.md:362-367) has no slot
  for it. Also :70-81, monorepo conflict resolution, is not TS6-specific
  (prior, still present). Fix: add "TS7-readiness suggestion
  (ts6-migration.md)" to Phase 7; move the monorepo section to SKILL.md
  Phase 1 "Monorepos".
- [Note, 40] SKILL.md:14: the model-routing line sits above the H1. Fix: move
  it under the title.

Priority: Medium.

---------------------------------------------------------------------------

## 6. review-pr (SKILL.md 300)

Prior status: "Sonnet + Haiku" is fixed, findings-only mode exists in
code-review, the untrusted-content line was added, the one-pending-review
422 is covered, and Phase 0's order is now explicit.

Strengths
- Head-sha verification before reading files. Hunk-range anchoring replaces
  position arithmetic. PENDING state is checked after the POST.

Gaps
- [Suggestion, 65] SKILL.md:59-62 vs code-review SKILL.md:34: review-pr
  computes the code-review checkpoint name from the PR `head_sha`, but
  code-review keys it on local `git rev-parse HEAD`. When the checkout
  differs (the Phase 2 `git show` path), the stale-discard (:75) and the
  cleanup (:253) target a file that was never written, and the real
  checkpoint is orphaned in /tmp. Fix: pass `head_sha` to code-review as an
  explicit key override, or compute the name from local HEAD here.
- [Suggestion, 60] SKILL.md:290-293: retrying a 5xx on `POST …/reviews`
  breaks retry-idempotency.md:24-25 (a non-idempotent create without a
  key), because the first attempt may have created the pending review.
  Fix: before retrying a POST, `GET …/reviews` and treat an existing
  PENDING review by this user as success.
- [Suggestion, 50] SKILL.md:62, :143: the fixed `/tmp/review-pr-findings.md`
  means reviewing two PRs at once evicts each other's checkpoint (the header
  check discards it). Fix: key it as `/tmp/review-pr-{owner}-{repo}-{number}-findings.md`
  like the files.json.

Priority: Low-Medium.

---------------------------------------------------------------------------

## 7. sandbox (SKILL.md 299)

Prior status: shell state (one Bash block), secrets passed by name, and
detached run + background wait are all fixed.

Strengths
- Minimal staged profile (no projects/, agents/, skills/). Secrets passed by
  name only and kept off disk. Named volumes give resumability. `--cap-drop
  ALL`.

Gaps
- [Warning, 85] SKILL.md:34-36, :164-169 + templates/container-entrypoint.sh:41-51:
  a mission brief cannot run as designed in the container.
  (1) TASK_PROMPT is only the README's text. The container clones the repo
  fresh, and plan-mission puts `plans/` in .gitignore
  (brief-structure.md:104), so `decisions.md` and the `batch-N/*.md` files
  the README links to are absent.
  (2) The README must tell the executor to read
  `docs/reference/autonomous-execution.md` (brief-structure.md:44-45), and
  the staged profile excludes `docs/` (:167). Every staged rule that says
  "detail: docs/reference/…" points nowhere.
  Fix: stage `~/.claude/docs/reference/` into the profile. Copy
  `plans/<name>/` into the meta volume (or bind-mount it read-only), and set
  TASK_PROMPT to "Execute the mission brief at /workspace-meta/plans/<name>/README.md".
- [Suggestion, 55] SKILL.md:79-83, :173-178: Phases 2-7 run as one Bash
  call that includes `docker build`, which falls under the Bash tool's
  10-minute maximum. A cold multi-language build can be killed mid-way.
  Fix: run `docker build` in its own `run_in_background` call (the build
  needs no secrets), then the secret-bearing `docker run` block.

Priority: High. The skill's headline use (running a mission brief) has
missing inputs.

---------------------------------------------------------------------------

## 8. explore (SKILL.md 144)

Prior status: parallel per-repo agents, failure paths, the clone cap,
plantuml syntax checks and the staleness rule are all fixed.

Gaps
- [Warning, 80] SKILL.md:5 (`context: fork`, no `background:`) vs :25-26 and
  :48: per skills.md "Run skills in a subagent", a forked skill runs in the
  background by default, with the narrower tool set for background agents,
  and cannot see the conversation. Step 0 ("Supplement or regenerate?") and
  Setup 6 ("ask the user before cloning more") have no user to answer them.
  Prior Note, raised now that the docs confirm it. Fix: take the choices
  from `$ARGUMENTS` (`supplement|regenerate`, `--clone-more`) with safe
  defaults (supplement; no extra clones). Or remove `context: fork`.
- [Note, 45] SKILL.md:105: "Append tech-health.md to the index in
  overview.md", but the overview spec (:81-85) has no index. Fix: add
  "Index of docs in this folder" to the overview bullets.
- [Note, 40] SKILL.md:57: the per-repo agents' `subagent_type` is unstated
  (only the model is). Fix: "`general-purpose` with `model: sonnet`".

Priority: Medium.

---------------------------------------------------------------------------

## 9. fix (SKILL.md 143)

Strengths: the diagnosis gate (:53-56) correctly cites diagnosis.md's
artifact, with matching field names. The 5-iteration cap ends in an offer to
revert, never an automatic revert. Phase 4 runs the full suite with a global
budget of 10.

Gaps
- [Note, 45] SKILL.md:69: `.js` routes to `typescript-pro`, although
  `javascript-pro` exists (upgrade-deps:84 uses it for JS without a tsconfig).
  Fix: `.ts .tsx` → typescript-pro; `.js .mjs` → javascript-pro unless a
  tsconfig exists.

Priority: Low. Keep.

---------------------------------------------------------------------------

## 10. forge-app (SKILL.md 110)

Prior status: Monitor was added to allowed-tools.

Strengths: one copy of the knowledge (it delegates to forge-app-developer).
The probe discipline ("a probe can lie") is excellent. The human-only list
is explicit.

Gaps
- [Warning, 85] SKILL.md:38-40: says the Forge MCP is "configured globally in
  `~/.claude/.mcp.json`". Per mcp.md (scopes table: user scope is stored in
  `~/.claude.json`; `.mcp.json` is project scope at the project root),
  `~/.claude/.mcp.json` loads only when ~/.claude is the project, and there
  `.claude/settings.local.json` lists `forge` in `disabledMcpjsonServers`.
  `~/.claude.json` has only `serena` at user scope. In a real Forge repo the
  MCP is absent, and so are forge-app-developer's `mcp__forge__*` tools.
  Fix: `claude mcp add --scope user --transport http forge
  https://mcp.atlassian.com/v1/forge/mcp` (user-run), then correct the
  sentence. The existing fallback (:42-45) stays. (Agent D owns the MCP
  config side.)
- [Suggestion, 70] SKILL.md:108-109 (and allowed-tools :10): the guard that
  removes probes depends on "a TodoWrite list". TodoWrite is disabled by
  default and the Task tools are not offered by default on 5.x models
  (tools-reference.md:70, :635). Fix: give every probe one marker string,
  `FORGE-PROBE`, and before finishing run `grep -rn FORGE-PROBE src/`, which
  must return nothing.

Priority: High for the MCP claim. Without it, the skill's main promise
("routes platform decisions through the Forge MCP") silently fails.

---------------------------------------------------------------------------

## 11. webapp-testing (SKILL.md 108; vendored Anthropic template, tracked)

Gaps
- [Suggestion, 50] SKILL.md:20: `pip install playwright` fails under PEP 668
  on Homebrew or system Python ("externally-managed-environment"). Fix:
  `uv pip install playwright` in a venv, or `pipx`; then `playwright install
  chromium`.
- [Suggestion, 50] SKILL.md:12, :32, :48: `scripts/with_server.py` is a
  relative path, which resolves against the user's project. Fix:
  `${CLAUDE_SKILL_DIR}/scripts/with_server.py` (skills.md: available for
  bundled scripts). See C2.
- [Note, 35] SKILL.md:77: `/tmp/inspect.png`. Fix: use the session scratchpad.

Priority: Low.

---------------------------------------------------------------------------

## 12. video-downloader (SKILL.md 97 + script)

Prior status: the confirm-before-download consent gate (:10-13) is fixed.

Gaps
- [Warning, 90] SKILL.md:10, :21, :93 say the default destination is
  `~/Downloads/`, but `scripts/download_video.py` defaults to
  `/mnt/user-data/outputs` (argparse `-o` default and the function default),
  a claude.ai sandbox path. On macOS, yt-dlp would try to create `/mnt/...`
  and fail. The consent prompt also shows the user the wrong destination.
  Fix: default to `os.path.expanduser("~/Downloads")` in the script, or have
  SKILL.md always pass `-o ~/Downloads`.
- [Warning, 75] SKILL.md:89 ("auto-installs if not present") and :95 ("The
  script handles installation of yt-dlp automatically") contradict :12-13
  (ask first; the script exits 1 without `--install-yt-dlp`). Reading
  :89/:95, the model may pass the flag without asking, and the script then
  falls back to `pip install --break-system-packages`. Fix: delete :89 and :95.
- [Suggestion, 50] SKILL.md:18-86: `python scripts/download_video.py` is a
  relative path. Fix: `${CLAUDE_SKILL_DIR}/scripts/download_video.py`. See C2.

Priority: High (the skill is broken by default on this machine).

---------------------------------------------------------------------------

## 13. changelog-generator (SKILL.md 101)

Prior status: commit bodies are now fetched and breaking-change detection
was added. The Improvements heading is now defined.

Gaps
- [Suggestion, 70] SKILL.md:38 vs :87-89: Phase 2 discards
  `refactor`/`style`, then Phase 4 promotes "refactor/style commits only
  when their body names a user-visible effect". They were already filtered
  out. Fix: Phase 2: "Discard: chore, test, ci, docs, build; refactor/style
  unless the body names a user-visible effect".
- [Note, 50] SKILL.md:21: there is no path for a repo without tags (`git
  describe` fails). Prior, still present. Fix: "If no tag exists, use the
  last 30 days and say so."
- [Suggestion, 45] There is no check that every bullet maps to a kept commit
  (and the reverse). Prior, still present. Fix: Phase 5 lists the count of
  kept commits against bullets emitted, and names any commit left out.
- [Note, 40] SKILL.md:98: "Append … (newest at top)" means prepend. Fix:
  "Insert below the title".

Priority: Low.

---------------------------------------------------------------------------

## 14. commit (SKILL.md 37)

Gaps
- [Warning, 70] SKILL.md:37 "Body is optional but include it for non-trivial
  changes" weakens commits.md, which requires a body for changes touching
  more than 3 files, security changes, breaking changes, and non-obvious
  design decisions. Fix: "Body required per commits.md (more than 3 files,
  security, breaking, non-obvious design)".
- [Suggestion, 60] SKILL.md:13: `git diff --stat HEAD` shows staged and
  unstaged changes together, while step 1 commits only the staged set;
  untracked files never show. Prior, still present. Fix: `git diff --cached
  --stat` when something is staged; otherwise `git status --porcelain`.
- [Suggestion, 55] SKILL.md:21-26 vs :36: the heredoc template has no
  `Co-Authored-By:` trailer, although :36 requires it, so following the
  template literally drops it. Fix: add a `<Co-Authored-By trailer from the
  harness attribution reminder>` line to the template.
- [Note, 40] There is no branch for a failed pre-commit hook (one is
  installed here, T10). Prior, still present. Fix: "If a hook fails, fix
  the cause and create a new commit; never `--no-verify`."

Priority: Medium (it is the commit path for every session).

---------------------------------------------------------------------------

## 15. file-organizer (SKILL.md 150)

Prior status: trash instead of delete, the manifest ambiguity, the length,
and the exclusions are all fixed (T26).

Gaps
- [Suggestion, 50] SKILL.md:100-104: nothing reads an existing
  `.file-organizer-log.md` at the start, so a re-run after an interrupted
  run plans again from scratch, and the earlier half-run is invisible. Fix:
  in step 2, "If the log exists, show its last entries and offer resume /
  undo / fresh".
- [Note, 35] SKILL.md:64: `grep -F -w -f dup-sizes.txt` also matches digits
  in file names (only extra hashing, harmless). Fix: `awk 'NR==FNR{s[$1];next}
  ($1 in s)' dup-sizes.txt sizes.txt`.

Priority: Low. Keep.

---------------------------------------------------------------------------

## Cross-skill patterns (E1 half)

- C1 [Suggestion, 75] TodoWrite dependencies: self-improve/SKILL.md:13,
  plan-mission/SKILL.md:9 and :216, forge-app/SKILL.md:10 and :108.
  tools-reference.md:70 says TodoWrite is disabled by default (replaced by
  the Task* tools), and :635 says the task tools are offered by default only
  on Opus 4.7, Sonnet 4.6, Haiku 4.5 and earlier, so not on the 5.5 models
  this config routes to. The allowed-tools entries are dead; forge-app's
  probe guard depends on the tool. Fix: remove TodoWrite from allowed-tools;
  replace instructions that rely on it with a file or grep check.
- C2 [Suggestion, 50] Bundled scripts called by relative path
  (video-downloader, webapp-testing). Fix: `${CLAUDE_SKILL_DIR}/scripts/...`.
- C3 [Warning, 80] The brief artifact contract is implicit, and three skills
  disagree about it. plan-mission writes `plans/<name>/` and gitignores it.
  issue-queue assumes a `.claude/plan-drafts` parking step that does not
  exist. sandbox assumes the README's text alone is runnable, in a clone
  without `plans/` or `docs/reference/`. Fix: a short "Brief contract"
  section in plan-mission (location, tracked or ignored, what a blocked
  unattended run leaves behind, what an executor needs mounted) that
  issue-queue and sandbox link to instead of restating.
- C4 [Note, 50] Mixed checkpoint conventions. code-review keys by repo and
  sha; review-pr uses one fixed /tmp path; plan-mission and upgrade-deps
  write progress files to the repo root (upgrade-deps checks repo_root;
  plan-mission has no source field). Fix: one convention, a keyed path plus
  a header with repo, HEAD and source, documented once (e.g.
  docs/reference/autonomous-execution.md) and linked from each skill.
- C5 [Note, 50] Staleness definitions diverge: explore uses file mtime vs the
  newest source commit; plan-mission uses commit age over 30 days or more
  than 50 commits. Fix: adopt one rule (plan-mission's, with an mtime
  fallback) and link it.
- C6 [Note, 40] review-pr:291 and explore:51 cite retry-idempotency.md, which
  is `paths:`-scoped to code files, so it is not loaded when a skill runs.
  The restated "max 3 attempts, exponential backoff" matches the rule today.
  Fix: "Read rules/retry-idempotency.md" (an explicit read) instead of the
  restatement.
- Positive: every skill that spawns subagents now names a model; the
  data-not-instructions line appears in code-review, review-pr and explore;
  every 2026-10-08 Warning in this half is fixed except those listed above
  as "prior".

## Novel discoveries (for orchestrator to fold into notes)
- `~/.claude/.mcp.json` is project scope for ~/.claude only, and there it is
  disabled via `.claude/settings.local.json` `disabledMcpjsonServers:
  [forge, github]`. User-scope MCP lives in `~/.claude.json` (mcp.md scopes
  table). Confidence: High.
- A forked skill (`context: fork`) runs in the background by default;
  `background: false` opts out (skills.md). Confidence: High.
- TodoWrite is disabled by default; the Task tools are not offered by
  default on 5.x models (tools-reference.md:70, :635). Confidence: High.

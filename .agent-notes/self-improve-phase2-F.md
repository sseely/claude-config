# Agent F — Rules and CLAUDE.md audit (2026-11-30)

Read in full: CLAUDE.md (60 lines, 2920 B), rules/*.md (23 files, 1180 lines;
1268 incl. CLAUDE.md + post-compact), post-compact-context.md (28 lines, 1892 B).
Agent sample: frontend-developer (01), typescript-pro (02), devops-engineer (03).
No surviving agent file was touched in the last 30 days (the only commit,
3c90657, archived 74 agents). Docs checked this run: code.claude.com
sub-agents, memory, context-window pages.

Prior-run (2026-10-08) status: FIXED — security/error-handling ID conflict,
code-reviewer CCN wording, post-compact Opus-vs-Fable line, model-routing stale
5.x claims, prompting-quality model names and tokenizer line, read-only
agents' notes rule, lsp allowlist caveat, env/naming merges, observability
`paths:`, post-compact diagnosis line. STILL PRESENT — rules line cap (below),
dependency-adoption gap (below). `/doctor prompt-audit` (model-routing.md:40)
is real (memory docs), not a dead reference.

Key new evidence (HIGH): the sub-agents doc says each subagent "gets its
system prompt, the delegation message, CLAUDE.md files (unless omitted)...";
this Agent F subagent's own context holds CLAUDE.md plus all 18 unscoped
rules, and none of the 5 `paths:` rules. No agent sets `omitClaudeMd`. The
context-window doc says "Project-root CLAUDE.md and unscoped rules:
Re-injected from disk" after compaction, and path-scoped rules load on
"Read, Write, or Edit" of a matching file (or single-file Bash read), and are
summarized away after compaction.

## Findings

### Critical

- **Critical — relative `docs/reference/` pointers resolve against the project
  cwd, not `~/.claude`.** `rules/autonomous-execution.md:7-8` "At mission start
  (and after every compaction), read `docs/reference/autonomous-execution.md`
  in full"; same pattern 23 times in 16 files (architecture.md:25,51,
  code-principles.md:24,85, parallelism.md:51,82, prompting-quality.md:3,66,
  post-compact-context.md:22, CLAUDE.md:32, ...). Zero use `~/.claude/docs/`,
  while CLAUDE.md spells rules as `~/.claude/rules/...`. Missions run in other
  repos, and `/sandbox` stages only "CLAUDE.md, rules/, hooks/, templates/"
  (its skill description), so the STOP/PUSH-FORWARD rules and quality gates
  the stub defers to are unreachable exactly where autonomy runs; a project's
  own `docs/reference/architecture.md` would silently shadow ours. Fix: rewrite
  every pointer as `~/.claude/docs/reference/<name>.md` (one sed), and either
  stage `docs/reference/` in `/sandbox` or inline the STOP list into the stub.
  E1/E2 should confirm what plan-mission/sandbox actually copy. Conf 75.

### Warnings

- **Warning — "subagents do not auto-load rules/" is false.**
  `rules/parallelism.md:46-47` "subagents start blank — no history, no
  CLAUDE.md, no auto-loaded `rules/`"; same claim in
  `docs/reference/agent-prompt-template.md:30` and the footer of 30 agent files
  (e.g. `agents/02-language-specialists/typescript-pro.md:146`) vs the
  sub-agents doc (CLAUDE.md files load unless `omitClaudeMd`) and this
  subagent's own context (18 unscoped rules present). Cost: every agent is
  told to re-Read 2-8 rule files already resident (typescript-pro: 8 files,
  ~17 KB) and orchestrators restate rule content in prompts. Fix:
  parallelism.md:46-47 → "subagents start without conversation history or auto
  memory; CLAUDE.md and unscoped rules load, path-scoped rules load only on a
  matching file read"; replace the agent footer with "Unscoped rules are
  already in context; Read a path-scoped one (api-design, diagrams,
  observability, retry-idempotency, string-formatting) before relying on it"
  (regenerate via scripts/normalize-agents.py). Conf 85.

- **Warning — main-session instructions now reach subagents and conflict
  with caller contracts.** `CLAUDE.md:6` "After completing a task, briefly
  summarize what was done ... Identify any agents used" vs
  `rules/prompting-quality.md:68-69` "Every Opus agent prompt should include:
  'Return only the structured result — no preamble, no trailing summary.'"
  Also `CLAUDE.md:29-30` "Present an outline for review before executing" and
  `rules/parallelism.md:8-9` "present it for review" reach subagents with no
  human to review. The harness labels CLAUDE.md as overriding, so the caller's
  brevity contract loses. Fix: prefix CLAUDE.md:5-6 and :29 with "In the main
  session:" and add "(a subagent follows its caller's output and review
  instructions)". Conf 65.

- **Warning — `rules/string-formatting.md:3` glob omits languages its own
  table covers.** Glob `**/*.{ts,tsx,js,mjs,py,go,rs,java,kt,cs,rb,php}` vs
  table rows `:35` "C#, Java, Kotlin, PowerShell" and `:39` "C++"; also misses
  jsx/cjs/mts/cts/swift/scala/c/h (clangd-lsp and swift-expert are installed).
  The same list is copied into observability.md:3 and retry-idempotency.md:3.
  Fix: extend all three to add `jsx,cjs,mts,cts,cpp,cc,cxx,hpp,h,c,ps1,psm1,
  swift,scala`. Conf 85.

- **Warning — `rules/observability.md:3` scope misses where alerting and
  dashboards get written.** Sections `:40-47` (burn-rate alerts) and `:59-65`
  (dashboards) apply to Prometheus/Alertmanager YAML, Terraform, Grafana JSON,
  none of which the source-code glob matches; devops-engineer.md:45 covers
  this only by an explicit Read. Meanwhile it loads on any frontend `.tsx` or
  `~/.claude/hooks/*.py` edit, where "On-call readiness (required before
  merge)" does not fit. Fix: add `**/*.{tf,hcl}`,
  `**/{alerts,monitoring,dashboards,prometheus,grafana}/**`,
  `**/*{alert,slo,rule}*.{yaml,yml}`. Conf 70.

- **Warning — Serena-driven edits bypass path-scoped rules.** Memory docs:
  a scoped rule "loads when Claude uses the Read, Write, or Edit tool on a
  matching file" (or a single-file Bash read). `rules/lsp.md:9,31-35` steer
  agents to LSP / Serena `find_symbol` + `replace_symbol_body`; a session that
  navigates and edits only via Serena never triggers string-formatting,
  retry-idempotency, or observability. Inference (docs don't mention MCP
  tools). Fix: probe with the T16 InstructionsLoaded method; if confirmed, add
  to lsp.md:31 "Read the target file once before editing it via Serena (loads
  path-scoped rules)". Conf 55.

- **Warning — rules line cap still has ~37% slack (prior finding, open).**
  `docs/fleet/charter.md:41-42` and `hooks/quality-gate.sh:204` cap
  `rules/*.md` at 2020 lines; actual 1180. T43
  (`plans/code-review-tasks-2026-10-08/batch-7/T43-line-cap-ratchet.md`) is
  written but batch 7 is unchecked in that README. Fix: execute T43 (cap =
  ceil(1180 × 1.05) = 1239). Conf 85.

- **Warning — `rules/code-principles.md:79-80` mandates camelCase across all
  languages.** "Symbol case: camelCase (functions/variables), PascalCase
  (classes/interfaces), UPPER_SNAKE_CASE (module-level constants)" is
  unscoped and contradicts PEP 8, Rust, and Go idioms and .NET method
  PascalCase; python-pro/rust-engineer receive it as a resident rule. Fix: "Use
  the language's idiomatic case (PEP 8, rustfmt, gofmt, .NET guidelines);
  JS/TS: camelCase / PascalCase / UPPER_SNAKE_CASE." Conf 75.

- **Warning — two "defaults" in `rules/parallelism.md`.** `:6` "Default to
  single-agent; split only when a specific bottleneck is demonstrated" vs
  `:53-55` "**Default rule:** If subtasks don't share write targets and don't
  depend on each other's output, run them in parallel." Fix: retitle `:53` "Once
  multi-agent is justified:" so the second one applies only after the first
  gate passes. Conf 70.

- **Warning — `rules/extended-thinking.md:3,26` treats thinking as something
  to turn on.** "Use extended thinking when..." / "invoke extended thinking
  before committing to one" vs `rules/model-routing.md:26-27` "thinking is
  adaptive-only there [all 5.x]" and `:61` "Thinking is always-on". A running
  model cannot invoke thinking or raise its own effort, so the self-assessment
  trigger (`:23-28`) gives it nothing to do. Fix: `:26` → "write out each
  approach's trade-offs (decision journal in autonomous mode) before choosing";
  `:3` → "Raise effort (`xhigh`/`max`) for ...". Conf 70.

### Suggestions

- **Suggestion — `post-compact-context.md:8-15,23-25` duplicates rules that
  are already re-injected.** The context-window doc: "Project-root CLAUDE.md and
  unscoped rules — Re-injected from disk." Model Routing, Commit Format, the
  Opus/Fable lines and the defect line repeat model-routing.md, commits.md, and
  diagnosis.md word for word. Only the brief re-read (`:2-7`), the counters
  (`:16-22`, whose source doc is not resident), and Write-Set (`:26-28`) add
  value. Fix: delete those sections (~800 B). Conf 80.
- **Suggestion — `post-compact-context.md:3-7` re-read list omits the
  protocol doc.** Steps (1)-(5) re-read the brief files but not
  `docs/reference/autonomous-execution.md`, which autonomous-execution.md:7
  says to re-read "after every compaction". A literal follower skips it.
  Fix: add "(0) `~/.claude/docs/reference/autonomous-execution.md`". Conf 60.
- **Suggestion — CLAUDE.md pointer sections duplicate resident rules.**
  `CLAUDE.md:17` (= research-sources.md), `:19-21`, `:23-25` (= diagnosis.md),
  `:46-48`, `:50-52` (= memory.md:9-14), `:54-56` (= commits.md:3-11), `:58-60`,
  plus `:41` "Agent descriptions are loaded automatically" and `:44`
  agent-team (env var not set in settings.json). Rules already load in every
  session and subagent and survive compaction, so these ~1.1 KB carry no new
  information. Fix: delete. If kept, `:21` "load automatically" is wrong for
  the 5 `paths:` rules; say so. Conf 75.
- **Suggestion — `rules/api-design.md:3-4` directory-only globs.** Misses
  NestJS `*.controller.ts` in feature dirs, Express `app.ts`/`server.ts`,
  FastAPI `routers/`/`main.py`, Rails `config/routes.rb` (a file;
  `**/routes/**/*` needs a dir), singular `router/`, and greenfield API design
  where no matching file has been touched yet. Fix: add
  `**/*{controller,router,routes,handler,endpoint}*.*`,
  `**/{router,routers}/**/*`. Conf 65.
- **Suggestion — `rules/parallelism.md:29-44` "File ownership rules" has 7
  bullets** vs `rules/prompting-quality.md:46-48` "≤6 hard prescriptive
  constraints" per section. Bullets 2 (`:31`) and 5 (`:37`) both say
  "collapse into a single agent". Fix: merge them. Conf 80.
- **Suggestion — `rules/model-routing.md:70` stale vocabulary.** "Max thinking
  for routine tasks | 2–4× tokens | Adaptive only for 3+ approaches"; on 5.x
  thinking is always adaptive (`:26-27`). Fix: "Max effort for routine tasks |
  … | `medium` default; `xhigh`/`max` only for 3+ approaches". Conf 70.
- **Suggestion — `rules/model-routing.md:63` vague pointer.** "see the
  model-config doc" names no file (none in docs/reference). Fix: cite
  `code.claude.com/docs/en/model-config`. Conf 60.
- **Suggestion — `rules/prompting-quality.md:8` vs `:11-13`.** Recommends
  Requirements keywords "('must', 'always', 'ensure')" then says "prefer
  scoping keywords over intensity escalation (`CRITICAL`, `MUST`)". The only
  difference is case. diagnosis.md:29 "(non-negotiable)" and :49 "**...are NOT
  stop conditions.**" use the escalation the rule warns against. Fix: say "plain
  lowercase requirement words are fine; avoid all-caps/emphatic escalation",
  and de-escalate diagnosis.md:29,49. Conf 50.
- **Suggestion — `rules/prompting-quality.md:20-30,44-50` are authoring rules
  resident in every project.** CLAUDE.md line cap, the charter cap and
  constraint budget only matter when editing config. Fix: move them to a new
  scoped rule with `paths: ["CLAUDE.md","rules/**","agents/**","skills/**"]`
  (resolves against cwd = ~/.claude), keeping register shifting and brevity
  resident because they apply to Agent-tool prompts. Owner call under AD-1.
  Conf 55.
- **Suggestion — `rules/prompting-quality.md:79-80` gives the model nothing to
  do.** "Start a new session when switching..." — the model cannot start
  sessions. Fix: "Suggest `/clear` or a new session to the user when ..." or
  delete. Conf 55.
- **Suggestion — `rules/pr-workflow.md:33` vs `:38`.** "Fix violations in the
  same file if the fix is 1-3 lines; include it in your commit" vs "Never
  accumulate unrelated fixes into a feature or bug-fix PR". Fix: `:38` "...
  beyond the 1-3-line same-file allowance". Conf 55.
- **Suggestion — `rules/architecture.md:23-24` ADR trigger "adds a
  dependency" is too broad.** Read literally, every new package needs an ADR.
  Fix: "adds a new runtime service/framework dependency". Conf 55.
- **Suggestion — `rules/parallelism.md:3` "~15× more tokens than
  single-agent dispatch" has no source and is likely misattributed.** Anthropic's
  multi-agent research post (memory, MEDIUM) gives ~15× vs chat and ~4× for a
  single agent. Fix: cite it and state both ratios. Conf 50.
- **Suggestion — coverage gap: dependency adoption / supply chain (prior,
  still open).** Nothing governs adding a package (vetting, pinning, lockfile
  commits). Fix: 3 lines in security.md. Conf 45.
- **Suggestion — coverage gap: main-session "ask first" actions.** Agents
  cite "the Explicit-permission-required category"
  (`agents/01-core-development/frontend-developer.md:30-31`), which is defined
  nowhere in rules/, docs/ or skills references (only archived agents mention
  it). Fix: drop the phrase in the agent (its parenthetical list suffices), or
  define the category once in security.md. Conf 80.
- **Suggestion — `agents/01-core-development/frontend-developer.md:39`
  misdescribes the rule.** "error-handling.md — error boundaries, graceful
  degradation", but error-handling.md covers neither. Fix: "throw vs return,
  message quality, external-call timeouts". Conf 80.

### Notes

- **Note — `rules/diagrams.md:4` `**/*.md` makes it effectively unscoped.**
  CLAUDE.md:52 and memory.md:9 have every session read `.agent-notes/*.md`
  first, so it loads anyway. But it is lost after compaction until the next
  .md read, and it never loads for a diagram drawn in a chat reply. Scoping
  saves about 0 B. Fix (optional): drop `paths:` (698 B). Conf 60.
- **Note — `rules/code-principles.md:66-67`** says "(500-line files, 30 NLOC
  functions, CCN 10, 5 params) — not restated here" after restating them.
  `:61` is an orphan line with no blank line before `## Complexity limits`.
  Fix: delete "— not restated here" and add a blank line. Conf 90.
- **Note — remaining isolation gaps.** Auto memory is not loaded into
  subagents (memory docs). Path-scoped rules load in a subagent only when it
  reads a matching file. These are now the only real ambient-context risks;
  the prior CLAUDE.md/.agent-notes isolation concern is moot.
- **Note — `agents/02-language-specialists/typescript-pro.md:137-144`** uses
  bare `testing.md` while the other sampled agents use `~/.claude/rules/...`.
  `:120` "Test coverage ≥90%" is looser than testing.md's 90/90/90. Becomes
  moot if the Required Rules footers are rewritten per the auto-load Warning.
- **Note — `post-compact-context.md:12-15`** restores the `(TN)` task-scope
  commit format in every compacted session, interactive ones included. The
  heading is not gated on a mission brief (moot if the section is deleted).

## Per-rule verdict table (performance per token)

Resident = loaded every session and, per this run's evidence, every subagent.
Bytes from `wc -c`.

| File | Bytes | Load | Verdict | One-line reason |
|---|---:|---|---|---|
| api-design.md | 668 | scoped | keep | Two sharp rules; widen globs |
| architecture.md | 3104 | resident | trim | Blast-radius order and escalation earn it; Evolutionary bullets are generic advice (~600 B) |
| autonomous-execution.md | 688 | resident | keep | Gate stub; make its pointer absolute (Critical) |
| code-principles.md | 3679 | resident | trim | Scope and defensive-code are high-yield; SOLID line, HTTP clients and orphan dead-code line are low; fix the camelCase scope |
| commits.md | 1437 | resident | keep | Overrides default attribution and format; examples could go (~400 B) |
| diagnosis.md | 3395 | resident | keep | Largest behavioral delta in the set; drop the "Scope of change" paragraph |
| diagrams.md | 698 | scoped (in effect resident) | keep | Negligible; scoping buys nothing |
| error-handling.md | 2951 | resident | keep | Concrete and gradable; the TS snippet (~250 B) is the only slack |
| extended-thinking.md | 1343 | resident | trim | Recast "invoke thinking" as effort / write-out-trade-offs; about half survives |
| logging.md | 1674 | resident | keep | Required fields and no-PII list are specific |
| lsp.md | 1800 | resident | trim | Priority order is useful; `:17-20` repeats `:12-13`; add the Serena/scoped-rule note |
| memory.md | 1438 | resident | keep | Already trimmed; template drives note quality |
| model-routing.md | 4867 | resident | trim | Largest resident rule; version-gate blockquote and pricing are lookup-grade, move to docs/reference (~1.2 KB) |
| observability.md | 3091 | scoped | keep | Scoping works; fix the glob (misses IaC/alert config) |
| parallelism.md | 4082 | resident | trim | Fix the false auto-load claim and the double default; move spawn-depth/resumption env-var detail to reference (~900 B) |
| pr-workflow.md | 2018 | resident | keep | Pre-existing-violations policy is unique; fix the internal tension |
| prompting-quality.md | 3694 | resident | trim | Move the authoring-only sections to a scoped rule (~1.3 KB); keep keywords, register, brevity |
| research-sources.md | 814 | resident | keep | Compact confidence table |
| retry-idempotency.md | 1855 | scoped | keep | Numeric policy; drop the stale 2026-09-02 HTML comment (`:16`) |
| security.md | 2042 | resident | keep | Small and specific; add 3 dependency-adoption lines |
| string-formatting.md | 2066 | scoped | keep | Scoped correctly; glob must cover its own table's languages |
| testability.md | 1997 | resident | keep | Shapes design; distinct from testing.md |
| testing.md | 1806 | resident | keep | Every line gradable |
| CLAUDE.md | 2920 | resident | trim | Pointer sections duplicate resident rules (~1.1 KB); scope :6 and :29 to the main session |
| post-compact-context.md | 1892 | on compaction | trim | Drop sections that duplicate re-injected rules (~800 B); add the protocol-doc re-read |

Aggregate: unscoped rules ≈ 42.8 KB plus CLAUDE.md 2.9 KB resident in every
session and every subagent. Realistic trim without behavior loss is ~6-7 KB
(prompting-quality 1.3, model-routing 1.2, CLAUDE.md 1.1, parallelism 0.9,
architecture 0.6, extended-thinking 0.6, code-principles 0.5), plus ~17 KB of
duplicate rule re-Reads per heavily-annotated subagent once the false auto-load
footer is fixed. No delete or merge verdicts this run; the two prior merge
candidates were merged in T14.

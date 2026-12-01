# Phase 2 Agent I - verdict pass (2026-11-30)

Synthesis of D, E1, E2, F, G, H and builtin notes. Lines from `wc -l` sweep (bash globstar). Est. tokens = lines x 13, an estimate, not a measurement.
Sweep covers rules/, agents/, skills SKILL.md + references/, hooks/. CLAUDE.md and post-compact-context.md are added from F/H (not in sweep). doc-docx/doc-pptx are git-ignored but swept. skills/_shared not in sweep spec.
H dead-content item about undated phase1 notes ignored per orchestrator.

## Counts

- rule: keep 15, trim 10, merge 0, delete 0
- agent: keep 36, trim 2, merge 0, delete 0
- skill: keep 24, trim 19, merge 0, delete 0
- hook: keep 24, trim 0, merge 0, delete 0

No merge or delete verdicts: F found none; H archive-if-unused for five *-setup skills is owner-gated, recorded as trim (split) here.

## Table

file | category | lines | est. tokens | verdict | reason
--- | --- | --- | --- | --- | ---
rules/api-design.md | rule | 19 | ~247 | keep | F: two sharp rules; widen the path globs (edit, not size)
rules/architecture.md | rule | 74 | ~962 | trim | F: Evolutionary-architecture bullets are generic (~600 B); blast-radius and escalation stay; narrow ADR "adds a dependency" trigger
rules/autonomous-execution.md | rule | 15 | ~195 | keep | F: gate stub; make docs/reference pointer absolute (~/.claude/docs/...)
rules/code-principles.md | rule | 85 | ~1105 | trim | F,H,G: drop SOLID pointer section and orphan line, scope camelCase/folder-layout to JS/TS and greenfield
rules/commits.md | rule | 40 | ~520 | keep | no D-H finding
rules/diagnosis.md | rule | 65 | ~845 | trim | H: Scope-of-change paragraph rewrites to ~24 words (-72%) and the autonomous-counter duplicate to one line; F rated keep
rules/diagrams.md | rule | 21 | ~273 | keep | F: negligible size; scoping buys nothing (optional drop of paths:)
rules/error-handling.md | rule | 76 | ~988 | keep | no D-H finding
rules/extended-thinking.md | rule | 30 | ~390 | trim | F,H: recast "invoke thinking" as effort / write-out trade-offs; about half survives
rules/logging.md | rule | 50 | ~650 | keep | no D-H finding
rules/lsp.md | rule | 39 | ~507 | trim | F,H: lines 15-20 repeat the priority list; add Serena read-before-edit note
rules/memory.md | rule | 38 | ~494 | keep | G W4: reword "do not re-investigate" to treat notes as claims to verify (edit, not size)
rules/model-routing.md | rule | 83 | ~1079 | trim | F,H: largest resident rule; collapse version-gate/Opus blockquotes, drop T42 and stale "Adaptive only" row (~1.2 KB)
rules/observability.md | rule | 71 | ~923 | keep | F: scoping works; extend glob to IaC/alert/dashboard files
rules/parallelism.md | rule | 82 | ~1066 | trim | F,H,G: fix false "no auto-loaded rules" claim, retitle second "Default rule", compress spawn-depth/resumption, merge 7 ownership bullets
rules/pr-workflow.md | rule | 43 | ~559 | keep | F: resolve 1-3-line allowance vs "never accumulate" tension (edit)
rules/prompting-quality.md | rule | 80 | ~1040 | trim | F: move authoring-only sections (line cap, constraint budget) to a scoped rule (~1.3 KB); drop "start a new session" line
rules/research-sources.md | rule | 14 | ~182 | keep | no D-H finding
rules/retry-idempotency.md | rule | 46 | ~598 | keep | H: resolve or delete the stale 2026-09-02 HTML comment (:16); F: extend glob
rules/security.md | rule | 55 | ~715 | keep | F: add 3 dependency-adoption lines; small and specific
rules/string-formatting.md | rule | 53 | ~689 | keep | F: extend glob to cover its own table languages
rules/testability.md | rule | 49 | ~637 | keep | F: shapes design; G N1 optional soften "Never mix"
rules/testing.md | rule | 52 | ~676 | keep | no D-H finding
agents/01-core-development/frontend-developer.md | agent | 43 | ~559 | trim | F,G: footer claim false (rules auto-load); error-handling.md description wrong (:39); undefined "Explicit-permission-required" phrase (:30-31)
agents/02-language-specialists/angular-architect.md | agent | 36 | ~468 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/cpp-pro.md | agent | 34 | ~442 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/csharp-developer.md | agent | 50 | ~650 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/dotnet-framework-4.8-expert.md | agent | 40 | ~520 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/golang-pro.md | agent | 34 | ~442 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/java-architect.md | agent | 48 | ~624 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/javascript-pro.md | agent | 34 | ~442 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/kotlin-specialist.md | agent | 34 | ~442 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/laravel-specialist.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/nextjs-developer.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/php-pro.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/python-pro.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/rails-expert.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/react-specialist.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/ruby-specialist.md | agent | 92 | ~1196 | keep | G W6: add standard Output format/Quality bar/Boundaries sections (grows 92 lines; no size trim)
agents/02-language-specialists/rust-engineer.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/spring-boot-engineer.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/swift-expert.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/02-language-specialists/typescript-pro.md | agent | 146 | ~1898 | trim | F,G: 146 lines, bare testing.md refs, rule footer re-reads resident rules, lacks Output/Quality bar/Boundaries sections (replace custom body bulk with standard sections)
agents/02-language-specialists/vue-expert.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/03-infrastructure/devops-engineer.md | agent | 50 | ~650 | keep | G W5: replace bare "local-equivalent command" with a runnable Quality bar line; footer regen
agents/04-quality-security/code-reviewer.md | agent | 35 | ~455 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/04-quality-security/debugger.md | agent | 65 | ~845 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/04-quality-security/performance-engineer.md | agent | 40 | ~520 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/04-quality-security/qa-expert.md | agent | 48 | ~624 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/04-quality-security/security-auditor.md | agent | 52 | ~676 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/04-quality-security/test-automator.md | agent | 44 | ~572 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/06-developer-experience/build-engineer.md | agent | 57 | ~741 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/06-developer-experience/dependency-manager.md | agent | 46 | ~598 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/06-developer-experience/documentation-engineer.md | agent | 45 | ~585 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/06-developer-experience/refactoring-specialist.md | agent | 50 | ~650 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/06-developer-experience/tooling-engineer.md | agent | 50 | ~650 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/07-specialized-domains/forge-app-developer.md | agent | 179 | ~2327 | keep | E1: mcp__forge__* tools absent outside ~/.claude until Forge MCP is added at user scope; no content defect
agents/08-business-product/technical-writer.md | agent | 84 | ~1092 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/explore.md | agent | 43 | ~559 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/plan.md | agent | 41 | ~533 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
agents/plantuml-visual-qa.md | agent | 304 | ~3952 | keep | no per-file D-H finding; systemic F/G footer fix applies via normalize-agents.py
skills/analytics-setup/SKILL.md | skill | 472 | ~6136 | trim | H,E2: 0 uses ever, 464-500 lines; split Operational Readiness/test lists to references/ (E2 X10) or archive if owner confirms unused; also fix E2 defects
skills/auth-setup/SKILL.md | skill | 500 | ~6500 | trim | H,E2: 0 uses ever, 464-500 lines; split Operational Readiness/test lists to references/ (E2 X10) or archive if owner confirms unused; also fix E2 defects
skills/brand-knowvah/SKILL.md | skill | 47 | ~611 | keep | E2: router split done; record project_type in Inputs
skills/changelog-generator/SKILL.md | skill | 101 | ~1313 | trim | H: 0 uses, ~130 tok/turn listing; add disable-model-invocation: true; E1 minor Phase 2/4 fix
skills/code-review/SKILL.md | skill | 354 | ~4602 | keep | E1: diff-scope inventory fix is behavior, not size; 43 uses, 60.8m tokens/7d
skills/commit/SKILL.md | skill | 37 | ~481 | keep | E1: align body rule with commits.md, add Co-Authored-By to template (small edits)
skills/compliance-setup/SKILL.md | skill | 464 | ~6032 | trim | H,E2: 0 uses ever, 464-500 lines; split Operational Readiness/test lists to references/ (E2 X10) or archive if owner confirms unused; also fix E2 defects
skills/doc-docx/SKILL.md | skill | 211 | ~2743 | trim | H: 0 uses, ~130 tok/turn listing; add disable-model-invocation: true (git-ignored, outside E1/E2 scope)
skills/doc-pptx/SKILL.md | skill | 493 | ~6409 | trim | H: 0 uses, ~90 tok/turn listing; add disable-model-invocation: true (git-ignored, outside E1/E2 scope)
skills/explore/SKILL.md | skill | 144 | ~1872 | keep | E1: context: fork vs interactive prompts; fix via $ARGUMENTS defaults
skills/file-organizer/SKILL.md | skill | 150 | ~1950 | keep | no D-H finding
skills/fix/SKILL.md | skill | 143 | ~1859 | trim | H: 0 uses, ~90 tok/turn listing; add disable-model-invocation: true; E1 note js->javascript-pro routing
skills/forge-app/SKILL.md | skill | 110 | ~1430 | trim | H,E1: 0 uses, ~120 tok/turn listing; E1 Warning: Forge MCP "configured globally" claim false, TodoWrite probe guard dead
skills/i18n-setup/SKILL.md | skill | 364 | ~4732 | keep | E2: ordering and stale version pins
skills/issue-queue/SKILL.md | skill | 205 | ~2665 | keep | E1: fix plan-drafts claim, add planner-blocked to exit-2 row, narrow "resume" trigger
skills/payments-setup/SKILL.md | skill | 497 | ~6461 | trim | H,E2: 0 uses ever, 464-500 lines; split Operational Readiness/test lists to references/ (E2 X10) or archive if owner confirms unused; also fix E2 defects
skills/plan-mission/SKILL.md | skill | 502 | ~6526 | trim | H,E1,G: 502 lines, most-used skill (576 uses/7d); move Unattended mode and Phase 8 tail to references/ (target <=300); fix Phase 8 vs unattended block, W1-W3, S1
skills/powerpoint-addin-setup/SKILL.md | skill | 364 | ~4732 | keep | E2: add manifest validate step
skills/project-bootstrap/SKILL.md | skill | 211 | ~2743 | keep | E2: reorder i18n after auth, document DbClient contract, derive summary from sub-skills
skills/review-pr/SKILL.md | skill | 300 | ~3900 | keep | E1: checkpoint key mismatch, 5xx retry on non-idempotent POST (edits)
skills/sandbox/SKILL.md | skill | 299 | ~3887 | trim | H,E1: 0 uses, ~160 tok/turn listing; E1 Warning: mission brief cannot run in container (plans/ and docs/ not staged)
skills/self-improve/SKILL.md | skill | 120 | ~1560 | keep | no D-H finding
skills/testing-setup/SKILL.md | skill | 472 | ~6136 | trim | H,E2: 0 uses ever, 464-500 lines; split Operational Readiness/test lists to references/ (E2 X10) or archive if owner confirms unused; also fix E2 defects
skills/upgrade-deps/SKILL.md | skill | 386 | ~5018 | keep | E1: reviewer lockfile-commit checklist conflict (edit)
skills/video-downloader/SKILL.md | skill | 97 | ~1261 | trim | H,E1: 0 uses, ~130 tok/turn listing; E1 Warning: default dest /mnt/user-data/outputs wrong, delete contradictory auto-install lines :89,:95
skills/webapp-testing/SKILL.md | skill | 108 | ~1404 | trim | H,E1: 0 uses, ~70 tok/turn listing; add disable-model-invocation: true; relative script paths
skills/brand-knowvah/references/react-app-path.md | skill | 395 | ~5135 | keep | no D-H finding
skills/brand-knowvah/references/vitepress-docs-site.md | skill | 245 | ~3185 | keep | no D-H finding
skills/code-review/references/checklists.md | skill | 245 | ~3185 | keep | E1: point complexity thresholds at code-principles.md (edit)
skills/code-review/references/scoring-rubric.md | skill | 106 | ~1378 | keep | E1: quote pr-workflow rule instead of paraphrase (edit)
skills/issue-queue/references/config.md | skill | 146 | ~1898 | trim | E1: per-project P/D/E roster is migration material; move values to project READMEs; gitignored binding source
skills/issue-queue/references/hook-contract.md | skill | 190 | ~2470 | trim | E1: cutover rollback checklist (:168-183) is one-time; move to .agent-notes once stable
skills/payments-setup/references/i18n-keys.md | skill | 63 | ~819 | keep | no D-H finding
skills/plan-mission/references/brief-structure.md | skill | 133 | ~1729 | keep | E1: replace :104 gitignore line with pointer to SKILL.md Phase 7 rule
skills/self-improve/references/finding-resolution.md | skill | 62 | ~806 | trim | E1: replace restated thresholds (:50-56) with pointer; fix step cite
skills/self-improve/references/fleet-monitoring-drift.md | skill | 81 | ~1053 | keep | no D-H finding
skills/self-improve/references/nist-refresh.md | skill | 87 | ~1131 | keep | E1: one-sentence wording fix (:3-5)
skills/self-improve/references/output-formats.md | skill | 89 | ~1157 | keep | no D-H finding
skills/self-improve/references/phase0-recall.md | skill | 57 | ~741 | keep | no D-H finding
skills/self-improve/references/phase1-research-agents.md | skill | 342 | ~4446 | trim | E1: drop completion paragraph (:338-341) duplicated in SKILL.md and stale fable version clause (:82)
skills/self-improve/references/phase2-audit-agents.md | skill | 390 | ~5070 | trim | E1: drop completion paragraph (:381-387); fix Agent I sweep glob (:342-347)
skills/self-improve/references/url-registry.md | skill | 81 | ~1053 | keep | no D-H finding
skills/upgrade-deps/references/ts6-migration.md | skill | 81 | ~1053 | keep | E1: move monorepo section to SKILL.md Phase 1 (net-zero)
hooks/_hooklib.py | hook | 43 | ~559 | keep | no D-H finding
hooks/check-complexity.py | hook | 309 | ~4017 | keep | no D-H finding
hooks/check-frontmatter.py | hook | 317 | ~4121 | keep | no D-H finding
hooks/edit-counter.py | hook | 117 | ~1521 | keep | D: not wired into any settings; wire into autonomous template PostToolUse so documented 3-edit STOP is enforced (owner alternative: delete with its test)
hooks/guard-bash.py | hook | 281 | ~3653 | keep | no D-H finding
hooks/nudge-search-tool.py | hook | 250 | ~3250 | keep | no D-H finding
hooks/test_autonomous_toggle.py | hook | 170 | ~2210 | keep | no D-H finding
hooks/test_check_complexity.py | hook | 392 | ~5096 | keep | D: fix non-hermetic fixtures (:32-36,145-158) so test_all passes
hooks/test_check_frontmatter.py | hook | 448 | ~5824 | keep | no D-H finding
hooks/test_edit_counter.py | hook | 124 | ~1612 | keep | D: pairs with edit-counter.py; delete only if the hook is deleted
hooks/test_guard_bash.py | hook | 172 | ~2236 | keep | no D-H finding
hooks/test_hooklib.py | hook | 214 | ~2782 | keep | no D-H finding
hooks/test_nudge_search_tool.py | hook | 110 | ~1430 | keep | no D-H finding
hooks/test_quality_gate.py | hook | 176 | ~2288 | keep | no D-H finding
hooks/_hooklib.sh | hook | 97 | ~1261 | keep | no D-H finding
hooks/autonomous-toggle.sh | hook | 137 | ~1781 | keep | D: marker re-touched 2026-11-30; call `off` from the issue-queue exit trap (no content defect)
hooks/log-hook-event.sh | hook | 38 | ~494 | keep | no D-H finding
hooks/log-instructions-loaded.sh | hook | 41 | ~533 | keep | no D-H finding
hooks/notify-on-stop.sh | hook | 54 | ~702 | keep | no D-H finding
hooks/project-init.sh | hook | 97 | ~1261 | keep | no D-H finding
hooks/quality-gate.sh | hook | 336 | ~4368 | keep | no D-H finding
hooks/record-turn-start.sh | hook | 23 | ~299 | keep | no D-H finding
hooks/session-start.sh | hook | 156 | ~2028 | keep | no D-H finding
hooks/setup-complexity.sh | hook | 76 | ~988 | keep | no D-H finding
CLAUDE.md | rule | 60 | ~780 | trim | F,H,G: pointer sections duplicate resident rules (~1.1 KB); scope :6/:29 to main session; cut Agents bullets to 3 (from F/H notes, not in wc sweep)
post-compact-context.md | rule | 28 | ~364 | trim | F,H: drop sections duplicating re-injected rules, compress counters, add protocol-doc re-read (~52%); (from F/H notes, not in wc sweep)

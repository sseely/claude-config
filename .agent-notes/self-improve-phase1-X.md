# Phase 1 Agent X — 2026-11-30

## Discovery Summary
- Queries run: 10 WebSearch (breadth sample across Claude Code, instruction following, compaction, multi-agent, reliability, anthropic.com/platform.claude.com domain-restricted, testing, human-AI, constraints); NOT all ~80 listed queries.
- Results evaluated: ~95 search hits; 10 fetched/verified as new candidates; 20 queue candidates fetched.
- Candidates added: 10 (instruction files: 2602.11988, 2606.13449, 2603.03456; reliability: 2607.09510; multi-agent: 2601.13295, anthropic multi-agent-research-system; compaction: 2610.02163; human-AI: 2611.10058, 2606.05391; testing: 2605.22175).
- Queue drain: 20 fetched, 20 promoted, 0 demoted. Candidate table 91 -> 81 rows.
- Quiet themes: tool-offloading/MCP/static-analysis queries not run this pass; no Nov-2026 Claude Code news surfaced (newest digest hits are May-Jun 2026).
- Note: uncited/expired demotion rules not applied (no row >270 days; cited-status not verifiable from registry).

## Candidates fetched (outcome)
Method: curl to scratch; arXiv abs pages judged on abstract text (B/C bar 500 chars), others on stripped text or .md size.
| URL | Outcome | Reason | Chars |
|---|---|---|---|
| arxiv 2608.11727 Harness-IF | Promote (C) | instruction following across coding-agent instruction surfaces; bears on rules/ | abs 1395 |
| arxiv 2608.02639 | Promote (C) | stacking collapse at ~20 constraints; constraint-budget rule | abs 1358 |
| arxiv 2604.15579 | Promote (C) | symbolic guardrails vs prompt rules; hooks rationale | abs 1738 |
| arxiv 2608.24641 | Promote (C) | prompt technique aging; prompting-quality.md | abs 1681 |
| arxiv 2510.00615 ACON | Promote (C) | compression guideline refinement; compaction | abs 1463 |
| arxiv 2505.02709 | Promote (C) | goal drift vs context length; autonomous execution | abs 1159 |
| arxiv 2608.05263 | Promote (C) | multi-agent failure modes/recovery; parallelism.md | abs 1704 |
| arxiv 2606.14831 | Promote (C) | constraint-evasive fabrication; diagnosis.md | abs 1867 |
| research.google scaling agent systems | Promote (C) | multi-agent helps parallel, hurts sequential; parallelism.md | 13145 |
| martinfowler reduce-friction-ai | Promote (C) | patterns for shared standards with AI assistants | 15785 |
| arxiv 2607.19257 | Promote (C) | instruction-count collapse; already cited in rules | abs 1890 |
| arxiv 2605.10039 | Promote (C) | CLAUDE.md structure vs adherence factorial study | abs 1800 |
| platform claude-prompting-best-practices | Promote (B) | Tier 1 canonical prompting guide | 82834 (.md) |
| code.claude.com best-practices | Promote (A) | official practices, overlaps steering post but primary | 52345 |
| code.claude.com permission-modes | Promote (A) | auto mode default; settings templates | 122594 |
| code.claude.com costs | Promote (A) | token cost guidance incl. agent teams; model-routing | 47313 |
| code.claude.com cross-session-messaging | Promote (A) | parallelism.md SendMessage rules | 37411 |
| code.claude.com prompt-caching | Promote (A) | cache TTL; compaction/cost | 43180 |
| code.claude.com workflows | Promote (A) | Workflow opt-in rules | 45722 |
| anthropic measuring-agent-autonomy | Promote (A) | official autonomy data; permissions/autonomous-execution | 38973 |

Demotions: none (all 200, no redirects off-domain, all above bars).

## New candidates added (10, all rel >=78, 9 arXiv preprints Tier 4 + 1 Tier 1)
2602.11988 (92), 2607.09510 (88), 2601.13295 (86), 2603.03456 (85), anthropic.com/research/multi-agent-research-system (85, fetched 26.7K chars), 2611.10058 (84), 2610.02163 (82), 2606.13449 (82), 2606.05391 (80), 2605.22175 (78). Abstracts verified (1.2-1.7K chars).
Seen but not added (cap/dup): platform release-notes overview (Tier 1, 158K chars, worth adding next run), arxiv 2608.16801, 2605.08580, 2605.23296.

## Observations
- Registry's table row regex trap: candidate rows are space-padded; match `\|\s*(\S+)\s+\|` not single-space.

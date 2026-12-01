# Phase 2 Step 0 — built-in auditors (2026-11-30, run from ~/.claude, claude 2.1.333, --model sonnet, 180 s timeout each)

## /doctor prompt-audit
not run: timed out headless twice (first run killed with the orchestrator fork at ~17:53; rerun rc=124 after 180 s, no output beyond startup warnings).

## Startup permission-rule warnings (printed by every headless run; source: ~/.claude/.claude/settings.json, the stale autonomous profile)
```
Permission allow rule (.claude/settings.json): Bash(bash scripts/test_*:*) mixes * with the trailing :* prefix syntax, so it is matched as a literal prefix (the * is not expanded) and matches only commands containing a literal * at that position. Replace that * with the exact value you mean.
Permission allow rule (.claude/settings.json): Bash(curl -s https://raw.githubusercontent.com/**:*) mixes * with the trailing :* prefix syntax, so it is matched as a literal prefix (the * is not expanded) and matches only commands containing a literal * at that position. Replace that * with the exact value you mean.
Permission allow rule (.claude/settings.json): Bash(python3 evals/*:*) mixes * with the trailing :* prefix syntax, so it is matched as a literal prefix (the * is not expanded) and matches only commands containing a literal * at that position. Replace that * with the exact value you mean.
Permission allow rule (.claude/settings.json): Bash(python3 hooks/*:*) mixes * with the trailing :* prefix syntax, so it is matched as a literal prefix (the * is not expanded) and matches only commands containing a literal * at that position. Replace that * with the exact value you mean.
Permission allow rule (.claude/settings.json): Bash(python3 scripts/*:*) mixes * with the trailing :* prefix syntax, so it is matched as a literal prefix (the * is not expanded) and matches only commands containing a literal * at that position. Replace that * with the exact value you mean.
Permission allow rule (.claude/settings.json): Bash(scripts/test_*.sh:*) mixes * with the trailing :* prefix syntax, so it is matched as a literal prefix (the * is not expanded) and will likely never match. Replace that * with the exact value you mean.
Permission allow rule (.claude/settings.json): Write(./**) is not matched by file permission checks — only Edit(path) rules are. Use Edit(./**) instead (Edit rules cover all file-editing tools).
```
Same `*` + trailing `:*` patterns exist in templates/autonomous-settings.json:78,95,96.

## Sign-in warning
Warning: this sign-in ends between 2026-12-07 and 2026-12-10 (in 6 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs.

## /skill-doctor
```
Skills loaded this session

  skill                                            source             context  7d tokens   uses  last used
  analytics-setup                                  userSettings             -          -     0×  never
  auth-setup                                       userSettings             -          -     0×  never
  brand-knowvah                                    userSettings             -          -     0×  never
  changelog-generator                              userSettings          ~130          -     0×  never
  commit                                           userSettings             -          -     0×  never
  compliance-setup                                 userSettings             -          -     0×  never
  doc-docx                                         userSettings          ~130          -     0×  never
  doc-pptx                                         userSettings           ~90          -     0×  never
  file-organizer                                   userSettings             -          -     0×  never
  fix                                              userSettings           ~90          -     0×  never
  forge-app                                        userSettings          ~120          -     0×  never
  payments-setup                                   userSettings             -          -     0×  never
  powerpoint-addin-setup                           userSettings             -          -     0×  never
  sandbox                                          userSettings          ~160          -     0×  never
  testing-setup                                    userSettings             -          -     0×  never
  video-downloader                                 userSettings          ~130          -     0×  never
  webapp-testing                                   userSettings           ~70          -     0×  never
  claude-code-setup:claude-automation-recommender  claude-code-setup     ~140          -     0×  never
  review-pr                                        userSettings             -          -     1×  88 days
  i18n-setup                                       userSettings             -          -     1×  87 days
  upgrade-deps                                     userSettings          ~150          -     8×  72 days
  project-bootstrap                                userSettings             -          -     5×  51 days
  explore                                          userSettings           ~80       3.8m    16×  2 days
  code-review                                      userSettings          ~120      60.8m    43×  today
  issue-queue                                      userSettings          ~140       1.6m    24×  today
  plan-mission                                     userSettings           ~90     353.3m   576×  today
  self-improve                                     userSettings          ~130      50.4m    16×  today

  context = this skill's one-line listing in the system prompt, included every turn
  (dash = not in the current listing, costs nothing; full SKILL.md loads only when it runs)
  7d tokens = tokens attributed to the skill over the last 7 days of sessions on this machine

8 skills loaded but never used. Each one adds to the system prompt every turn. Disable in /skills, or remove from .claude/skills.
1 plugin skill loaded but never used, from claude-code-setup. Each one adds to the system prompt every turn. Plugin skills can't be turned off individually — disable the plugin in /plugin.

Plugins not used recently

  claude-code-setup  last used 177 days ago
  csharp-lsp  last used 143 days ago
  jdtls-lsp  last used 143 days ago
  rust-analyzer-lsp  last used 143 days ago

  Manage these in /plugin
```

## /usage
```
You are currently using your subscription to power your Claude Code usage

Current week (all models): 10% used · resets Dec 7 at 9am (America/Chicago)
Current week (Fable): 6% used · resets Dec 7 at 9am (America/Chicago)

What's contributing to your usage?
Approximate · sessions on this machine only · shares overlap

Last 24h · 2781 requests · 16 sessions
  62%  Review sessions active over many hours · whole sessions with requests in 8 or more separate hours
  55%  Start fresh when you switch tasks · run /clear
  28%  Run fewer sessions at once · up to 7 at once
  25%  Check which model "general-purpose" subagents use
  14%  Trim ~/git/knowvah/dot-engine-queue/CLAUDE.md · 2k tokens per request
  Top skills: /code-review 4%, /plan-mission 4%, /self-improve 1%, /doctor 1%
  Top subagents: general-purpose 25%, code-review 15%, self-improve 11%, tooling-engineer 4%, javascript-pro 1%, plan-mission 1%

Last 7d · 16195 requests · 123 sessions
  73%  Start fresh when you switch tasks · run /clear
  50%  Check which models your subagents use · share covers whole sessions, not only subagents
  19%  Trim ~/git/knowvah/elk-engine-queue/CLAUDE.md · 4k tokens per request
  16%  Review sessions active over many hours · whole sessions with requests in 8 or more separate hours
  11%  Run fewer sessions at once · up to 7 at once
  Top skills: /plan-mission 10%, /code-review 1%
  Top subagents: general-purpose 8%, claude 6%, code-review 2%, typescript-pro 1%, self-improve 1%, debugger 1%, fork 1%, tooling-engineer 1%
```

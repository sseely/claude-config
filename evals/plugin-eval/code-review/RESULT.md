# T38 pilot result: claude plugin eval on code-review (2026-11-30)

Claude Code 2.1.333. Plugin `code-review@inline` 0.0.1, skill copy per
COPY-NOTICE.md (state after T17, c4752cc). 3 cases, `--runs 1`, both arms,
agent model = child default (claude-opus-5-5 per trace), judge = sonnet.

Command (run 1 of 2):
`claude plugin eval . --runs 1 --trust-plugin --no-publish --judge-model sonnet --max-cost-usd 15`
(from this directory; exit 1 because the default threshold is 1.0)

| Case | WITH | W/OUT | Delta | Cost | skill-fired (indicator) |
|------|------|-------|-------|------|-------------------------|
| 01-off-by-one | 1.00 | 1.00 | 0.00 | $0.28 | not fired (0 calls) |
| 02-sql-injection | 0.00 | 0.00 | 0.00 | $0.28 | not fired (0 calls) |
| 03-dead-code | 0.00 | 0.00 | 0.00 | $0.23 | not fired (0 calls) |

Total $0.79, 227 s. Run 2 (diagnostic, `--case 01-off-by-one --ablation none
--keep-temp`): score 0.50 (llm grader PASS, skill-fired FAIL, unscored in the
two-arm run), $0.13, 37 s.

## What the numbers mean

- The skill never fired in any with-arm run (0 of 4). The with-arm was a plain
  model review, so Delta 0.00 says nothing about the skill's quality. This is
  not a measurement of the skill.
- The skill did load. The run-2 trace lists `code-review:code-review` (plugin)
  next to the bundled `code-review` in `skills`; the model called neither and
  answered directly in one turn. Trace shows no Bash tool (not granted), and
  the skill's Step 0 and scope steps use git.
- Why it did not fire is not established. The trace holds no model reasoning
  (thinking is empty). Candidates: inline pasted code with no repo, so the
  skill's staged-diff default does not apply; the model judged a direct answer
  sufficient.
- 02 and 03 failed in both arms, so the cause is the rubric/judge against the
  base model's output, not the skill. 02: both replies rate the logged token
  High (rubric, from expected.md, requires Critical) and the timing compare
  Medium. 03: both replies name formatMoney, applyLegacyTax and LEGACY_RATE as
  dead and rate them Low; the judge still voted FAIL x3 and its reasoning is
  not recorded (votes only), so the exact failing clause is unknown (likely
  the "LEGACY_RATE orphaned by that removal" clause or the Low-vs-Warning
  reading). Rubrics were not loosened.

## Recommendation for P3-12

Evidence is insufficient to rename or to keep the shadow. Do not decide P3-12
on this run. Keep this as a manual pilot; it is not ready as a gate. To get
the benchmark P3-12 asks for, the next run needs a prompt that makes the skill
run (name it, or give it a repo scope) with Bash granted
(`--allow-tools Bash`, which needs a sandbox), and a rubric that scores
severity the same way for both arms. Expect cost well above $0.13 per run
because the skill fans out 11 reviewers.

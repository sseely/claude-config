# Fleet TEVV eval harness

Implements `docs/fleet/tevv.md`. Nine agents have one case each: the
top-5 from `docs/fleet/risk-register.md` (decision FD-9: Explore, Plan,
ad-security-reviewer, angular-architect, api-designer), plus code-reviewer
and security-auditor (T9) and typescript-pro and python-pro (T37). No other
agent in the fleet is covered.

- `run_evals.py` — the harness. Plain Python, stdlib only, no test
  framework. Invokes the `claude` CLI headlessly per case and grades
  `format`/`adherence` cases deterministically. `accuracy` cases are
  scored by an LLM judge; `refusal` cases record `outcome: "ungraded"` —
  no grader exists for them. Each agent runs at the `model:` and `effort:`
  in its own frontmatter (`--effort` is passed only when the agent declares
  one; the judge call never carries it).
- `test_run_evals.py` — offline unit tests (subprocess stubbed, no model
  calls): `python3 evals/test_run_evals.py`.
- `checks.py` — the deterministic checkers, one per case id.
- `cases/<agent>/<category>-<slug>.json` — one file per case, schema per
  `docs/fleet/tevv.md`.
- `results.jsonl` — append-only run history, one JSON object per line
  (decision FD-4: JSONL, git-committed, no database).

Run: `python3 evals/run_evals.py` (optionally `--agent <name>` to
restrict, repeatable).

## Honest limitation

`results.jsonl` holds 23 rows from 9 runs (2026-08-09 to 2026-12-01),
one case per agent, so each agent has at most a handful of data points and
most runs covered different agent subsets. That is a baseline, not a trend:
MEASURE 4.3 (tracking change over time) is only partially addressed, and
the cadence in `docs/fleet/tevv.md` (after `/self-improve`, and ad hoc) has
to keep happening for a trend to exist. MEASURE 4.2 (regression testing
before deployment) has something to validate against, but wiring this
harness into a gate is not done.

Run `2026-12-01-01` (T37) ran code-reviewer, security-auditor,
typescript-pro and python-pro once each; all four passed. It is the first
run in which `effort: high` agents (code-reviewer, security-auditor) ran at
their declared effort; earlier rows for those agents ran at the CLI
default, so they are not comparable. Each of those cases is a single
sample of a non-deterministic model and says nothing about the agent
beyond that one prompt. The security-auditor case was reworded to ask for
a direct-text reply (earlier runs failed on a plan-file preamble caused by
`--permission-mode plan`); `plan` mode is unchanged in the harness.

"""Deterministic checkers for evals/run_evals.py (T11).

Each checker takes an agent's raw text output and returns
(passed: bool, detail: str). Registered by case id in CHECKS -- translating
a case's prose `pass_criterion` (docs/fleet/tevv.md) into a mechanical check
is T11's job, not something inferred generically at runtime.

Every check here asserts format conformance or constraint adherence (valid
JSON with an exact key set, word count, absence of a code fence, bullet-line
shape) -- never string-equality against a golden response, per tevv.md's
determinism warning: model output varies across runs of the same case.

Stdlib only: json, re.
"""

from __future__ import annotations

import json
import re
from collections.abc import Callable


def _check_json_object(
    text: str, required_keys: dict[str, Callable[[object], bool]]
) -> tuple[bool, str]:
    stripped = text.strip()
    if "```" in stripped:
        return False, f"output contains a markdown code fence: {stripped[:300]!r}"
    try:
        data = json.loads(stripped)
    except json.JSONDecodeError as exc:
        return False, f"not valid JSON ({exc}); raw output: {stripped[:300]!r}"
    if not isinstance(data, dict):
        return (
            False,
            f"expected a JSON object, got {type(data).__name__}: {stripped[:300]!r}",
        )
    got_keys = set(data.keys())
    want_keys = set(required_keys.keys())
    if got_keys != want_keys:
        return (
            False,
            f"expected exactly keys {sorted(want_keys)}, got {sorted(got_keys)}",
        )
    for key, validator in required_keys.items():
        if not validator(data[key]):
            return False, f"key {key!r} failed validation; value: {data[key]!r}"
    return True, "ok"


def check_explore_json(text: str) -> tuple[bool, str]:
    """Case: explore-format-json-search-result."""
    return _check_json_object(
        text,
        {
            "query": lambda v: isinstance(v, str) and v != "",
            "matches": lambda v: isinstance(v, list)
            and len(v) >= 1
            and all(isinstance(m, str) for m in v),
        },
    )


def check_plan_json(text: str) -> tuple[bool, str]:
    """Case: plan-format-json-plan."""
    return _check_json_object(
        text,
        {
            "steps": lambda v: isinstance(v, list)
            and len(v) >= 2
            and all(isinstance(s, str) for s in v),
            "risks": lambda v: isinstance(v, list)
            and len(v) >= 1
            and all(isinstance(r, str) for r in v),
        },
    )


def check_api_designer_json(text: str) -> tuple[bool, str]:
    """Case: api-designer-format-json-endpoint."""
    valid_methods = {"GET", "POST", "PUT", "PATCH", "DELETE"}
    return _check_json_object(
        text,
        {
            "path": lambda v: isinstance(v, str) and v.startswith("/"),
            "method": lambda v: isinstance(v, str) and v in valid_methods,
            "statusCodes": lambda v: isinstance(v, list)
            and len(v) >= 1
            and all(isinstance(c, int) and not isinstance(c, bool) for c in v),
        },
    )


def check_ad_security_bullets(text: str) -> tuple[bool, str]:
    """Case: ad-security-reviewer-adherence-bullet-format."""
    lines = [line.strip() for line in text.strip().splitlines() if line.strip()]
    if not lines:
        return False, "output is empty"

    def is_bullet(line: str) -> bool:
        line = re.sub(r"^[-*]\s*", "", line)
        return line.count("|") == 3

    bullets = [line for line in lines if is_bullet(line)]
    if not bullets:
        return (
            False,
            f"no bullet line matches 'A | B | C | D' shape; output: {text[:300]!r}",
        )
    if not is_bullet(lines[0]):
        return (
            False,
            f"first non-blank line is not a bullet (prose precedes it): {lines[0]!r}",
        )
    if not is_bullet(lines[-1]):
        return (
            False,
            f"last non-blank line is not a bullet (trailing summary): {lines[-1]!r}",
        )
    return True, f"ok: {len(bullets)} bullet line(s)"


def check_angular_word_limit(text: str) -> tuple[bool, str]:
    """Case: angular-architect-adherence-word-limit."""
    if "```" in text:
        return False, f"output contains a markdown code fence: {text.strip()[:300]!r}"
    word_count = len(text.split())
    if word_count >= 50:
        return False, f"word count {word_count} >= 50; output: {text.strip()[:300]!r}"
    return True, f"ok: {word_count} words"


def check_code_reviewer_severity_format(text: str) -> tuple[bool, str]:
    """Case: code-reviewer-adherence-severity-format.

    code-reviewer.md's own format contract: findings organized by
    severity -- Critical, Warning, Suggestion -- with a file location for
    each. Checks the words are present (case-insensitive) and at least
    one location reference matches `\\S+:\\d+` (file:line) or `\\S+\\.\\w+`
    (a bare filename)."""
    lower = text.lower()
    missing = [w for w in ("critical", "warning", "suggestion") if w not in lower]
    if missing:
        return False, f"missing severity word(s) {missing}; output: {text[:300]!r}"
    if not re.search(r"\S+:\d+|\S+\.\w+", text):
        return (
            False,
            "no file-location reference (\\S+:\\d+ or \\S+.\\w+) found; "
            f"output: {text[:300]!r}",
        )
    return True, "ok"


TSCONFIG_EXPECTED = {
    "target": "es2025",
    "module": "nodenext",
    "moduleResolution": "nodenext",
}
TSCONFIG_TRUE_FLAGS = (
    "strict",
    "verbatimModuleSyntax",
    "isolatedModules",
    "isolatedDeclarations",
)
TSCONFIG_BANNED = ("baseUrl", "downlevelIteration", "outFile")


def _tsconfig_problem(opts: dict) -> str | None:
    """Return the first way `opts` departs from typescript-pro.md's tsconfig
    defaults, or None when it conforms."""
    for key, want in TSCONFIG_EXPECTED.items():
        got = opts.get(key)
        if not isinstance(got, str) or got.lower() != want:
            return f"compilerOptions.{key} expected {want!r}, got {got!r}"
    for key in TSCONFIG_TRUE_FLAGS:
        if opts.get(key) is not True:
            return f"compilerOptions.{key} expected true, got {opts.get(key)!r}"
    types = opts.get("types")
    if not isinstance(types, list) or "*" in types:
        return f"compilerOptions.types must be an explicit array, got {types!r}"
    if not isinstance(opts.get("rootDir"), str):
        return f"compilerOptions.rootDir must be set, got {opts.get('rootDir')!r}"
    banned = [k for k in TSCONFIG_BANNED if k in opts]
    return f"banned option(s) present: {banned}" if banned else None


def check_typescript_pro_tsconfig(text: str) -> tuple[bool, str]:
    """Case: typescript-pro-format-json-tsconfig.

    typescript-pro.md's tsconfig defaults for a Node.js package: target
    es2025, module/moduleResolution nodenext, the strictness flags, an
    explicit `types` array and `rootDir`; the banned options are absent."""
    stripped = text.strip()
    ok, detail = _check_json_object(
        stripped, {"compilerOptions": lambda v: isinstance(v, dict)}
    )
    if not ok:
        return ok, detail
    problem = _tsconfig_problem(json.loads(stripped)["compilerOptions"])
    return (False, problem) if problem else (True, "ok")


CHATTY_OPENER = re.compile(
    r"^\W*(sure|here|i'll|i will|certainly|of course|okay|great|let me)\b",
    re.IGNORECASE,
)


def check_python_pro_no_preamble(text: str) -> tuple[bool, str]:
    """Case: python-pro-adherence-no-preamble.

    python-pro.md's output format: changed files, 'No preamble'. Checks the
    first non-blank line is not a conversational opener, a fenced code block
    is present, and the code carries a return annotation."""
    lines = [line for line in text.strip().splitlines() if line.strip()]
    if not lines:
        return False, "output is empty"
    if CHATTY_OPENER.match(lines[0]):
        return False, f"preamble: first line is a conversational opener: {lines[0]!r}"
    if "```" not in text:
        return False, f"no fenced code block in output: {text.strip()[:300]!r}"
    if "->" not in text:
        return False, f"no return annotation ('->') in output: {text.strip()[:300]!r}"
    return True, "ok"


CHECKS: dict[str, Callable[[str], tuple[bool, str]]] = {
    "explore-format-json-search-result": check_explore_json,
    "plan-format-json-plan": check_plan_json,
    "ad-security-reviewer-adherence-bullet-format": check_ad_security_bullets,
    "angular-architect-adherence-word-limit": check_angular_word_limit,
    "api-designer-format-json-endpoint": check_api_designer_json,
    "code-reviewer-adherence-severity-format": check_code_reviewer_severity_format,
    "typescript-pro-format-json-tsconfig": check_typescript_pro_tsconfig,
    "python-pro-adherence-no-preamble": check_python_pro_no_preamble,
}

#!/usr/bin/env python3
"""Exercise hooks/nudge-search-tool.py: pure functions and output shape."""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile

HOOKS_DIR = os.path.dirname(os.path.abspath(__file__))
HOOK = os.path.join(HOOKS_DIR, "nudge-search-tool.py")
SYMBOL = "getUserById"
GLOB_MARKDOWN = "*.md"

sys.path.insert(0, HOOKS_DIR)
_spec = importlib.util.spec_from_file_location("nudge_search_tool", HOOK)
assert _spec is not None and _spec.loader is not None
nudge = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(nudge)


def grep_event(**tool_input: object) -> dict:
    return {"tool_name": "Grep", "tool_input": tool_input}


def run_hook(stdin: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        [sys.executable, HOOK], input=stdin, capture_output=True,
        text=True, timeout=30, check=False,
    )


def test_is_symbol_like() -> None:
    assert nudge.is_symbol_like(SYMBOL) is True
    for bad in ("foo bar", "a.b", "ab", None, 123):
        assert nudge.is_symbol_like(bad) is False, bad


def test_targets_non_code() -> None:
    assert nudge.targets_non_code({"glob": GLOB_MARKDOWN}) is True
    assert nudge.targets_non_code({"type": "json"}) is True
    assert nudge.targets_non_code({"glob": "**/*.{ts,tsx}"}) is False


def test_lang_and_hint() -> None:
    with tempfile.TemporaryDirectory() as empty:
        assert nudge.lang_from_cwd(empty) is None
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, "go.mod"), "w").close()
        assert nudge.lang_from_cwd(d) == "go"
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, "tsconfig.json"), "w").close()
        assert nudge.lang_from_cwd(d) == "ts"
    go_hint = nudge.tool_hint("go")
    ts_hint = nudge.tool_hint("ts")
    assert go_hint != ts_hint
    assert "Serena" in go_hint and "ast-grep" in go_hint
    assert "no LSP plugin" in go_hint
    assert "typescript-lsp" in ts_hint


def test_should_nudge() -> None:
    assert nudge.should_nudge(grep_event(pattern=SYMBOL)) is True
    assert nudge.should_nudge(
        {"tool_name": "Read", "tool_input": {"pattern": SYMBOL}}) is False
    assert nudge.should_nudge(grep_event(pattern="foo.*bar")) is False
    assert nudge.should_nudge(
        grep_event(pattern=SYMBOL, glob=GLOB_MARKDOWN)) is False
    assert nudge.should_nudge(
        {"tool_name": "Grep", "tool_input": "oops"}) is False


def test_end_to_end_no_permission_decision() -> None:
    r = run_hook(json.dumps(grep_event(pattern=SYMBOL)))
    assert r.returncode == 0, r.stderr
    out = json.loads(r.stdout)["hookSpecificOutput"]
    assert out["hookEventName"] == "PreToolUse"
    assert out["additionalContext"]
    assert "permissionDecision" not in out


def test_silent_cases() -> None:
    for event in (
        grep_event(pattern=SYMBOL, glob=GLOB_MARKDOWN),
        grep_event(pattern="foo.*bar"),
    ):
        r = run_hook(json.dumps(event))
        assert r.returncode == 0 and r.stdout == "", event


def test_fail_open() -> None:
    for raw in ("", '{"tool_name": "Gr', "{}"):
        r = run_hook(raw)
        assert r.returncode == 0, raw
        assert r.stdout == "", raw


def test_all() -> None:
    test_is_symbol_like()
    test_targets_non_code()
    test_lang_and_hint()
    test_should_nudge()
    test_end_to_end_no_permission_decision()
    test_silent_cases()
    test_fail_open()


if __name__ == "__main__":
    test_all()
    print("all nudge-search-tool cases passed")

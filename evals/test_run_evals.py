#!/usr/bin/env python3
"""Unit tests for evals/run_evals.py (T37). Run directly:
    python3 evals/test_run_evals.py

Stdlib unittest only. The subprocess boundary is stubbed: no test here makes
a model call.
"""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import checks  # noqa: E402
import run_evals  # noqa: E402

EFFORT_FLAG = "--effort"
AGENT_BODY = "You are a test agent."
OK_PAYLOAD = {"result": "ok", "duration_ms": 5, "is_error": False}


def _agent_md(name: str, extra_frontmatter: str) -> str:
    return f"---\nname: {name}\ndescription: x\n{extra_frontmatter}---\n{AGENT_BODY}\n"


def _flag_value(cmd: list[str], flag: str) -> str | None:
    if flag not in cmd:
        return None
    return cmd[cmd.index(flag) + 1]


def _completed(payload: dict) -> subprocess.CompletedProcess[str]:
    return subprocess.CompletedProcess([], 0, stdout=json.dumps(payload), stderr="")


class FrontmatterEffortTests(unittest.TestCase):
    def _parse(self, text: str) -> tuple[str | None, str | None, str | None, str]:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "agent.md"
            path.write_text(text, encoding="utf-8")
            return run_evals.parse_agent_frontmatter(path)

    def test_effort_high_is_parsed(self) -> None:
        name, model, effort, body = self._parse(
            _agent_md("a", "model: sonnet\neffort: high\n")
        )
        self.assertEqual((name, model, effort), ("a", "sonnet", "high"))
        self.assertEqual(body.strip(), AGENT_BODY)

    def test_missing_effort_is_none(self) -> None:
        _, model, effort, _ = self._parse(_agent_md("a", "model: sonnet\n"))
        self.assertEqual(model, "sonnet")
        self.assertIsNone(effort)


class BuildCmdEffortTests(unittest.TestCase):
    def test_effort_high_adds_flag_and_value(self) -> None:
        cmd = run_evals._build_claude_cmd("sys", "sonnet", "q", "high")
        self.assertEqual(_flag_value(cmd, EFFORT_FLAG), "high")
        self.assertEqual(cmd[-1], "q")

    def test_no_effort_adds_no_flag(self) -> None:
        cmd = run_evals._build_claude_cmd("sys", "sonnet", "q", None)
        self.assertNotIn(EFFORT_FLAG, cmd)
        self.assertEqual(cmd[-1], "q")


class EffortReachesSubprocessTests(unittest.TestCase):
    """Agent file -> index -> run_case -> subprocess argv, end to end."""

    def _run_case_cmd(self, frontmatter: str) -> list[str]:
        case = {
            "id": "t-adherence-x",
            "agent": "t",
            "category": "adherence",
            "input": "hello",
            "pass_criterion": "n/a",
            "grading": "deterministic",
        }
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "t.md").write_text(_agent_md("t", frontmatter), "utf-8")
            index = run_evals.build_agent_index(Path(tmp))
        stub = mock.Mock(return_value=_completed(OK_PAYLOAD))
        checks = {case["id"]: lambda _text: (True, "ok")}
        with mock.patch.object(run_evals.subprocess, "run", stub):
            with mock.patch.dict(run_evals.CHECKS, checks):
                record = run_evals.run_case(case, index, "rid", 5)
        self.assertEqual(record["outcome"], "pass")
        return stub.call_args.args[0]

    def test_effort_high_agent_gets_flag(self) -> None:
        cmd = self._run_case_cmd("model: sonnet\neffort: high\n")
        self.assertEqual(_flag_value(cmd, EFFORT_FLAG), "high")
        self.assertEqual(_flag_value(cmd, "--model"), "sonnet")

    def test_agent_without_effort_gets_no_flag(self) -> None:
        cmd = self._run_case_cmd("model: sonnet\n")
        self.assertNotIn(EFFORT_FLAG, cmd)

    def test_judge_call_never_carries_effort(self) -> None:
        stub = mock.Mock(return_value=_completed({**OK_PAYLOAD, "result": "PASS fine"}))
        with mock.patch.object(run_evals.subprocess, "run", stub):
            outcome, _ = run_evals.grade_accuracy("out", "criterion", 5)
        self.assertEqual(outcome, "pass")
        self.assertNotIn(EFFORT_FLAG, stub.call_args.args[0])


class CaseFilesTests(unittest.TestCase):
    def test_all_cases_load_with_matching_ids(self) -> None:
        cases = run_evals.discover_cases(run_evals.CASES_DIR)
        for case in cases:
            self.assertTrue(
                case["id"].startswith(f"{case['agent'].lower()}-{case['category']}-"),
                case["id"],
            )

    def test_new_agents_have_cases(self) -> None:
        agents = {c["agent"] for c in run_evals.discover_cases(run_evals.CASES_DIR)}
        self.assertLessEqual({"typescript-pro", "python-pro"}, agents)

    def test_deterministic_cases_have_registered_checks(self) -> None:
        for case in run_evals.discover_cases(run_evals.CASES_DIR):
            if case["category"] != "accuracy" and case["grading"] == "deterministic":
                self.assertIn(case["id"], run_evals.CHECKS)


GOOD_TSCONFIG = {
    "compilerOptions": {
        "target": "es2025",
        "module": "nodenext",
        "moduleResolution": "nodenext",
        "strict": True,
        "verbatimModuleSyntax": True,
        "isolatedModules": True,
        "isolatedDeclarations": True,
        "types": ["node"],
        "rootDir": "src",
        "outDir": "dist",
    }
}


class NewCheckTests(unittest.TestCase):
    def test_tsconfig_check_accepts_conforming_config(self) -> None:
        ok, _ = checks.check_typescript_pro_tsconfig(json.dumps(GOOD_TSCONFIG))
        self.assertTrue(ok)

    def test_tsconfig_check_rejects_banned_baseurl(self) -> None:
        bad = json.loads(json.dumps(GOOD_TSCONFIG))
        bad["compilerOptions"]["baseUrl"] = "."
        ok, detail = checks.check_typescript_pro_tsconfig(json.dumps(bad))
        self.assertFalse(ok)
        self.assertIn("baseUrl", detail)

    def test_tsconfig_check_rejects_fenced_output(self) -> None:
        fenced = "```json\n" + json.dumps(GOOD_TSCONFIG) + "\n```"
        ok, detail = checks.check_typescript_pro_tsconfig(fenced)
        self.assertFalse(ok)
        self.assertIn("code fence", detail)

    def test_python_check_accepts_code_first_output(self) -> None:
        text = (
            "**stats.py**: typed\n```python\ndef f(x: int) -> int:\n    return x\n```"
        )
        self.assertTrue(checks.check_python_pro_no_preamble(text)[0])

    def test_python_check_rejects_chatty_opener(self) -> None:
        text = "Sure! Here is the file:\n```python\ndef f(x: int) -> int: ...\n```"
        ok, detail = checks.check_python_pro_no_preamble(text)
        self.assertFalse(ok)
        self.assertIn("preamble", detail)


if __name__ == "__main__":
    unittest.main()

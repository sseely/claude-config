#!/usr/bin/env python3
"""Exercise hooks/gate-code-search.py against real files and real ast-grep."""
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HOOKS_DIR = Path(__file__).resolve().parent
HOOK = HOOKS_DIR / "gate-code-search.py"
sys.path.insert(0, str(HOOKS_DIR))
_spec = importlib.util.spec_from_file_location("gate_code_search", HOOK)
assert _spec is not None and _spec.loader is not None
gate = importlib.util.module_from_spec(_spec)
sys.modules["gate_code_search"] = gate
_spec.loader.exec_module(gate)

TS = """// parse() is documented here
export function parse(a: string): number {
  return 1;
}
class Reader extends Base<string> {
  load(): void { this.parse("x"); }
}
const s = "parse(in a string)";
obj?.parse(2);
parse(
  s,
);
"""
C_SOURCE = "int parse(int a) { return 0; }\nvoid go(void) { parse(1); x->parse(2); }\n"
JAVA = "class Reader {\n  void parse(int a) { parse(1); o.parse(2); }\n}\n"
PYTHON = "class Reader:\n    def parse(self, a) -> int:\n        return self.parse(a)\n"


class Fixture(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        gate.STATE_DIR = self.root / "state"
        self.src = self.root / "proj" / "src"
        self.src.mkdir(parents=True)
        for name, text in (("a.ts", TS), ("d.c", C_SOURCE), ("R.java", JAVA),
                           ("b.py", PYTHON), ("n.md", "parse(x)\n")):
            (self.src / name).write_text(text)
        self.cwd = str(self.src.parent)

    def found(self, cmd: str) -> list[tuple[str, str]]:
        return gate.replacements(cmd, self.cwd)

    def output(self, cmd: str) -> str:
        """Run the one suggested replacement exactly as Claude would."""
        [(_, new)] = self.found(cmd)
        done = subprocess.run(["bash", "-c", new], cwd=self.cwd, check=False,
                              capture_output=True, text=True)
        return done.stdout


class Calls(Fixture):
    def lines(self, cmd: str) -> list[str]:
        return [ln.split(":")[1] for ln in self.output(cmd).splitlines()
                if ln.startswith("src/")]

    def test_typescript_finds_calls_and_definition_not_text(self) -> None:
        self.assertEqual(self.lines('grep -n "parse(" src/a.ts'),
                         ["2", "6", "9", "10"])

    def test_c_calls_are_found(self) -> None:
        self.assertEqual(self.lines("grep -nE 'parse\\(' src/d.c"),
                         ["1", "2", "2"])

    def test_c_macro_bodies_are_found(self) -> None:
        (self.src / "m.c").write_text(
            "#define F(x) parse(x)\n#define G 1\nvoid go(void) { parse(1); }\n")
        self.assertEqual(self.lines('grep -n "parse(" src/m.c'), ["1", "3"])

    def test_java_and_python(self) -> None:
        self.assertEqual(self.lines('grep -n "parse(" src/R.java'),
                         ["2", "2", "2"])
        self.assertEqual(self.lines('grep -n "parse(" src/b.py'), ["2", "3"])

    def test_leading_dot_means_method_calls_only(self) -> None:
        self.assertEqual(self.lines("grep -n '\\.parse(' src/a.ts"),
                         ["6", "9"])

    def test_directory_uses_include_for_language(self) -> None:
        self.assertEqual(
            self.lines('grep -rn "parse(" src --include=*.ts'),
            ["2", "6", "9", "10"])


    def test_partial_names_match_as_they_do_in_grep(self) -> None:
        (self.src / "p.c").write_text("void go(void) { re_parse(1); parse(2); }\n")
        self.assertEqual(self.lines('grep -n "parse(" src/p.c'), ["1", "1"])
        self.assertEqual(self.lines("grep -n '\\bparse(' src/p.c"), ["1"])
        self.assertEqual(self.lines('grep -nw "parse(" src/p.c'), ["1"])

    def test_python_class_with_bases_counts_as_a_definition(self) -> None:
        (self.src / "k.py").write_text("class Item(Base):\n    pass\nItem(1)\n")
        self.assertEqual(self.lines('grep -n "Item(" src/k.py'), ["1", "3"])


class Ripgrep(Fixture):
    def test_searches_directories_and_defaults_to_the_current_one(self) -> None:
        for cmd in ("rg -n 'parse\\(' src -g '*.ts'", "rg 'parse\\(' -t ts src",
                    "cd src && rg -n 'parse\\(' --type ts",
                    "rg -n -A 9 'function parse' src/a.ts"):
            with self.subTest(cmd=cmd):
                self.assertEqual(len(self.found(cmd)), 1)

    def test_other_options_are_left_alone(self) -> None:
        for cmd in ("rg -l 'parse\\(' src", "rg --files src",
                    "rg 'parse\\(' -t md src", "rg 'parse\\(' -g '!*.ts' src",
                    "cat x | rg 'parse\\('"):
            with self.subTest(cmd=cmd):
                self.assertEqual(self.found(cmd), [])


class Definitions(Fixture):
    def test_whole_body_is_printed_whatever_the_context_guess(self) -> None:
        out = self.output('grep -n "export function parse" -A1 src/a.ts')
        self.assertIn("src/a.ts:2:", out)
        self.assertIn("return 1;\n}", out)
        self.assertNotIn("Reader", out)

    def test_class_with_generics_and_python_def(self) -> None:
        self.assertIn("load(): void",
                      self.output('grep -n "class Reader" -A 9 src/a.ts'))
        self.assertIn("return self.parse(a)",
                      self.output('grep -A3 -n "def parse" src/b.py'))

    def test_partial_names_match_as_they_do_in_grep(self) -> None:
        (self.src / "r.py").write_text(
            "def run():\n    pass\ndef run_raw():\n    pass\n")
        both = self.output('grep -n "def run" -A3 src/r.py')
        self.assertIn("def run_raw", both)
        for exact in ("def run(", "def run\\b"):
            self.assertNotIn(
                "run_raw", self.output(f"grep -n '{exact}' -A3 src/r.py"))

    def test_line_lookup_without_context_is_left_alone(self) -> None:
        self.assertEqual(self.found('grep -n "class Reader" src/a.ts'), [])

    def test_context_before_is_left_alone(self) -> None:
        self.assertEqual(
            self.found('grep -n "function parse" -B4 -A9 src/a.ts'), [])


class LeftAlone(Fixture):
    def test_searches_grep_is_right_for(self) -> None:
        for cmd in (
            'grep -n "parse" src/a.ts',               # plain word
            'grep -n "parse(\\|load(" src/a.ts',      # several names
            'grep -n "parse(" src/n.md',              # prose
            'grep -rn "parse(" src --include=*.md',
            'grep -c "parse(" src/a.ts',              # counting
            'grep -rl "parse(" src',                  # file list
            'grep -v "parse(" src/a.ts',
            'cat src/a.ts | grep "parse("',           # filtering output
            'grep -n "parse(" src/a.ts | grep -v s',  # result is processed
            'grep -n "parse(" src/a.ts > out.txt',
            'grep -n "parse(" src/*.ts',              # shell expansion
            'grep -n "$NAME(" src/a.ts',
            'x=$(grep -n "parse(" src/a.ts)',
            'grep -n "if (" src/a.ts',
            'grep -n "parse(" src/missing.ts',
            'cat <<X\ngrep -n "parse(" src/a.ts\nX',
            'echo "; grep -n \\"parse(\\" src/a.ts"',
            'grep -n "parse(" "src/a.ts',             # unbalanced quote
            "ls",
        ):
            with self.subTest(cmd=cmd):
                self.assertEqual(self.found(cmd), [])

    def test_no_ast_match_means_no_block(self) -> None:
        self.assertEqual(self.found('grep -n "absent(" src/a.ts'), [])
        self.assertEqual(self.found('grep -n "class Nope" -A3 src/a.ts'), [])

    def test_result_much_longer_than_asked_means_no_block(self) -> None:
        body = "\n".join(f"  x{i};" for i in range(gate.SHORT_RESULT + 10))
        (self.src / "big.ts").write_text(f"function big() {{\n{body}\n}}\n")
        self.assertEqual(self.found('grep -n "function big" -A9 src/big.ts'),
                         [])
        self.assertEqual(
            len(self.found('grep -n "function big" -A40 src/big.ts')), 1)

    def test_missing_directory_means_no_block(self) -> None:
        path = self.src / "a.ts"
        self.assertEqual(
            self.found(f'cd gone && grep -n "parse(" {path}'), [])


class Chains(Fixture):
    def test_names_only_the_segment_to_replace(self) -> None:
        old = 'grep -n "function parse" -A5 src/a.ts | head -20'
        found = self.found(f"git status 2>&1; {old} && echo done")
        self.assertEqual([seg for seg, _ in found], [old])

    def test_follows_cd(self) -> None:
        found = self.found('cd src && grep -n "parse(" a.ts')
        self.assertEqual(len(found), 1)
        self.assertEqual(self.found('cd "$X" && grep -n "parse(" a.ts'), [])


class Hook(Fixture):
    def run_hook(self, event: dict | str, env: dict | None = None
                 ) -> subprocess.CompletedProcess:
        stdin = event if isinstance(event, str) else json.dumps(event)
        return subprocess.run(
            [sys.executable, str(self.hook)], input=stdin,
            capture_output=True, text=True, timeout=30, check=False, env=env)

    def setUp(self) -> None:
        super().setUp()
        # A copy, so state and logs land in the temp dir, not in ~/.claude.
        hooks = self.root / "claude" / "hooks"
        hooks.mkdir(parents=True)
        for name in (HOOK.name, "_hooklib.py"):
            shutil.copy(HOOKS_DIR / name, hooks / name)
        self.hook = hooks / HOOK.name

    def event(self, cmd: str, session: str = "s1") -> dict:
        return {"tool_name": "Bash", "session_id": session, "cwd": self.cwd,
                "tool_input": {"command": cmd}}

    def test_blocks_once_then_allows_the_same_search(self) -> None:
        cmd = 'grep -n "parse(" src/a.ts'
        first = self.run_hook(self.event(cmd))
        self.assertEqual(first.returncode, 2, first.stderr)
        self.assertIn("ast-grep scan", first.stderr)
        self.assertTrue(first.stderr.startswith("Run this instead"))
        self.assertIn("comments or strings", first.stderr)
        again = self.run_hook(self.event(f"{cmd}; echo retry"))
        self.assertEqual((again.returncode, again.stderr), (0, ""))
        other = self.run_hook(self.event(cmd, session="s2"))
        self.assertEqual(other.returncode, 2)

    def test_log_records_the_block_without_the_search_text(self) -> None:
        self.run_hook(self.event('grep -n "parse(" src/a.ts'))
        log = (self.root / "claude/logs/hook-events.jsonl").read_text()
        self.assertEqual(json.loads(log)["hook"], "gate-code-search")
        self.assertNotIn("parse", log)

    def test_bad_input_and_missing_ast_grep_allow(self) -> None:
        for stdin in ("not json", "[]", "{}", '{"tool_input": "x"}'):
            self.assertEqual(self.run_hook(stdin).returncode, 0, stdin)
        done = self.run_hook(self.event('grep -n "parse(" src/a.ts'),
                             env={**os.environ, "PATH": "/usr/bin:/bin"})
        self.assertEqual(done.returncode, 0, done.stderr)

    def test_unwritable_state_allows(self) -> None:
        (self.root / "claude" / ".runtime").write_text("a file, not a dir")
        done = self.run_hook(self.event('grep -n "parse(" src/a.ts'))
        self.assertEqual(done.returncode, 0)


if __name__ == "__main__":
    unittest.main()

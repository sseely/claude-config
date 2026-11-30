#!/usr/bin/env python3
"""Tests for quality-gate.sh: gate-line separator, trusted root, failure
counter and test-glob discovery.

Every case runs a COPY of the script inside a throwaway tree so the real
~/.claude (counter dir, marker, fleet block) is never touched: CLAUDE_DIR is
derived from the script's own location.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / "quality-gate.sh"
GATES = ".claude-quality-gates"
Failures = list[tuple[str, str]]


def report(ok: bool, label: str, failures: Failures, detail: str = "") -> None:
    print(f"  {'PASS' if ok else 'FAIL'}  {label:50} {detail}")
    if not ok:
        failures.append((label, detail))


class Tree:
    """Fake ~/.claude with HOME=<tmp>/home and the script copied in."""

    def __init__(self, tmp: str) -> None:
        self.root = Path(os.path.realpath(tmp))
        self.claude = self.root / "claude"
        self.home = self.root / "home"
        (self.claude / "hooks").mkdir(parents=True)
        (self.home / "git").mkdir(parents=True)
        shutil.copy(SCRIPT, self.claude / "hooks" / "quality-gate.sh")

    def project(self, rel: str, gates: str) -> Path:
        d = self.root / rel
        d.mkdir(parents=True, exist_ok=True)
        (d / GATES).write_text(gates)
        return d

    def run(
        self, project: Path, **env: str
    ) -> subprocess.CompletedProcess[str]:
        full = {"PATH": os.environ["PATH"], "HOME": str(self.home)}
        full.update(env)
        return subprocess.run(
            ["bash", str(self.claude / "hooks" / "quality-gate.sh"), str(project)],
            capture_output=True, text=True, env=full, check=False,
        )

    def counter(self, project: Path) -> dict[str, int] | None:
        key = hashlib.sha1(str(project).encode()).hexdigest()
        path = self.claude / ".runtime" / "gate-failures" / f"{key}.json"
        return json.loads(path.read_text()) if path.exists() else None


def check_separator(failures: Failures) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        t = Tree(tmp)
        p = t.project("home/git/proj", "lint: echo ok\necho a:b\n")
        out = t.run(p).stdout
        report("--- Gate: lint ---" in out, "name: command names the gate", failures)
        report("--- Gate: echo ---" in out and "Command: echo a:b" in out,
               "bare line keeps colon, named by first word", failures)
        report("--- Gate: echo a ---" not in out, "no split at first colon", failures)


def check_trust(failures: Failures) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        t = Tree(tmp)
        sentinel = t.root / "sentinel"
        gates = f"touch: touch {sentinel}\n"
        p = t.project("elsewhere/proj", gates)
        r = t.run(p)
        report(not sentinel.exists() and "REFUSED" in r.stdout and r.returncode == 1,
               "untrusted repo refused, nothing executed", failures,
               f"rc={r.returncode}")
        r = t.run(p, QG_TRUST="1")
        report(sentinel.exists() and "REFUSED" not in r.stdout,
               "QG_TRUST=1 runs untrusted repo", failures)
        sentinel.unlink()
        t.run(t.project("home/git/proj", gates))
        report(sentinel.exists(), "repo under ~/git runs without override", failures)
        sentinel.unlink()
        (t.claude / GATES).write_text(gates)
        r = t.run(t.claude)
        report(sentinel.exists() and "REFUSED" not in r.stdout,
               "fake CLAUDE_DIR runs without override", failures)


def check_counter(failures: Failures) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        t = Tree(tmp)
        flag = t.root / "pass-flag"
        p = t.project("home/git/proj", f"g: test -f {flag}\n")
        marker = p / ".claude" / "mission-active"
        marker.parent.mkdir()
        marker.touch()
        r1 = t.run(p)
        report(t.counter(p) == {"g": 1} and "STOP" not in r1.stdout,
               "run 1: counter 1, no STOP", failures, str(t.counter(p)))
        r2 = t.run(p)
        report(t.counter(p) == {"g": 2} and "STOP (condition 2)" in r2.stdout
               and "'g'" in r2.stdout and r2.returncode != 0,
               "run 2: counter 2, STOP naming g, non-zero", failures)
        flag.touch()
        r3 = t.run(p)
        report(t.counter(p) == {"g": 0} and "STOP" not in r3.stdout
               and r3.returncode == 0, "pass resets counter, no STOP", failures)
        flag.unlink()
        marker.unlink()
        outs = [t.run(p) for _ in range(3)]
        report(t.counter(p) == {"g": 0} and all("STOP" not in o.stdout for o in outs)
               and outs[-1].returncode == 1,
               "no marker: counter untouched, no STOP, rc 1", failures)
    with tempfile.TemporaryDirectory() as tmp:
        t = Tree(tmp)
        p = t.project("home/git/p2", "g: false\n")
        (p / ".claude").mkdir()
        (p / ".claude" / "mission-active").touch()
        t.run(p)
        report(t.counter(p) == {"g": 1}, "fresh tree starts at 1", failures)


def build_fleet(t: Tree) -> None:
    c = t.claude
    (c / "hooks" / ".venv" / "bin").mkdir(parents=True)
    (c / "hooks" / ".venv" / "bin" / "python").symlink_to(sys.executable)
    (c / "hooks" / "check-frontmatter.py").write_text("")
    (c / "scripts").mkdir()
    (c / "scripts" / "gen-fleet-inventory.py").write_text("")
    (c / "rules").mkdir()
    (c / "rules" / "a.md").write_text("x\n")
    (c / "agents").mkdir()
    (c / "skills").mkdir()


def check_glob(failures: Failures) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        t = Tree(tmp)
        build_fleet(t)
        c = t.claude
        marks = {}
        for rel in ("hooks/test_zz.py", "scripts/test_zz.py", "scripts/test_zz.sh"):
            m = t.root / rel.replace("/", "_")
            marks[rel] = m
            body = (f"open({str(m)!r}, 'w').close()\n" if rel.endswith(".py")
                    else f"touch {m}\n")
            (c / rel).write_text(body)
        r = t.run(c)
        ran = all(m.exists() for m in marks.values())
        report(ran, "all three globs executed", failures,
               "" if ran else r.stdout[-200:])
        report("hook-tests | PASS" in r.stdout, "hook-tests passes", failures)
        (c / "scripts" / "test_zz.sh").write_text("exit 1\n")
        r = t.run(c)
        report("hook-tests | FAIL" in r.stdout, "failing test_*.sh fails hook-tests",
               failures)


def main() -> int:
    failures: Failures = []
    for fn in (check_separator, check_trust, check_counter, check_glob):
        print(fn.__name__)
        fn(failures)
    print(f"\n{len(failures)} failure(s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

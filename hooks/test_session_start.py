#!/usr/bin/env python3
"""Exercise hooks/session-start.sh branch by branch (S-016).

Hermetic: the hook runs from a copy in a temp hooks/ dir (so its HOOKS_DIR,
lizard venv probe and setup-complexity.sh are synthetic), with HOME pointed at
the temp dir (so ~/.claude/logs writes stay inside it), a `timeout` shim on
PATH, and CLAUDE_AUTO_INSTALL_TOOLS removed (so nothing is ever installed).
Nothing reads or writes real user state.

Branches covered: resume cost warning (fires / below threshold / wrong
source), tool availability, lizard present vs. auto-setup success vs. setup
failure, privilege-elevation detector (identical / differing / absent).

Not covered here, by design: the `compact` re-injection of
post-compact-context.md. session-start.sh has no source-dependent branch for
it; that injection is a separate SessionStart `compact` hook in settings.json
(`cat ~/.claude/post-compact-context.md`), outside this script. A compact
payload is still run below to pin that this script does not inject it.
"""
import contextlib
import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
from collections.abc import Generator
from dataclasses import dataclass
from pathlib import Path

HOOKS_DIR = Path(__file__).resolve().parent
HOOK_NAME = "session-start.sh"
LIB_NAME = "_hooklib.sh"
RESUME_WARNING_MARK = "Resumed session re-sends"
ELEVATION_MARK = "AUTONOMOUS PERMISSIONS ARE LIVE"
SETUP_MARK = "Setting up lizard complexity checker"
CANARY = "POST-COMPACT-CANARY-9f3c"
TIMEOUT_SHIM = '#!/usr/bin/env bash\nshift\nexec "$@"\n'
EXECUTABLE = stat.S_IRWXU

FAILURES: list[str] = []


@dataclass
class Sandbox:
    root: Path
    hooks: Path
    home: Path
    bin: Path
    project: Path


def check(name: str, cond: bool, detail: str = "") -> None:
    if not cond:
        FAILURES.append(f"{name}: {detail}")


def write_exec(path: Path, body: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body)
    path.chmod(EXECUTABLE)


@contextlib.contextmanager
def sandbox(lizard: bool = True, setup_exit: int = 0) -> Generator[Sandbox, None, None]:
    with tempfile.TemporaryDirectory() as td:
        root = Path(td).resolve()
        sb = Sandbox(root, root / "hooks", root / "home", root / "bin",
                     root / "project")
        for d in (sb.hooks, sb.home, sb.bin, sb.project):
            d.mkdir()
        for name in (HOOK_NAME, LIB_NAME):
            shutil.copy(HOOKS_DIR / name, sb.hooks / name)
        write_exec(sb.bin / "timeout", TIMEOUT_SHIM)
        write_exec(sb.hooks / "setup-complexity.sh",
                   f"#!/usr/bin/env bash\nexit {setup_exit}\n")
        if lizard:
            write_exec(sb.hooks / ".venv" / "bin" / "lizard", "#!/bin/sh\n")
        yield sb


def run_hook(sb: Sandbox, payload: str = "") -> tuple[int, str]:
    env = {k: v for k, v in os.environ.items()
           if k != "CLAUDE_AUTO_INSTALL_TOOLS"}
    env["HOME"] = str(sb.home)
    env["PATH"] = f"{sb.bin}{os.pathsep}{env.get('PATH', '')}"
    proc = subprocess.run(
        ["bash", str(sb.hooks / HOOK_NAME)], input=payload, env=env,
        cwd=sb.project, capture_output=True, text=True, timeout=60,
    )
    return proc.returncode, proc.stdout


def resume_payload(tokens: int, source: str = "resume") -> str:
    return json.dumps({
        "source": source, "prompt_cache_likely_expired": True,
        "context_tokens": tokens, "estimated_cache_write_usd": 1.5,
    })


def test_resume_warning_fires() -> None:
    with sandbox() as sb:
        code, out = run_hook(sb, resume_payload(150000))
    check("resume warning exit", code == 0, str(code))
    check("resume warning text",
          f"{RESUME_WARNING_MARK} ~150000 tokens uncached" in out
          and "~$1.50 to re-cache" in out, out)


def test_resume_warning_suppressed() -> None:
    cases = {
        "below threshold": resume_payload(99999),
        "startup source": resume_payload(150000, source="startup"),
        "compact source": resume_payload(150000, source="compact"),
        "malformed json": "{not json",
        "empty payload": "",
    }
    for label, payload in cases.items():
        with sandbox() as sb:
            code, out = run_hook(sb, payload)
        check(f"no resume warning ({label}) exit", code == 0, str(code))
        check(f"no resume warning ({label})", RESUME_WARNING_MARK not in out,
              out)


def test_compact_source_not_reinjected_here() -> None:
    with sandbox() as sb:
        (sb.home / ".claude").mkdir()
        (sb.home / ".claude" / "post-compact-context.md").write_text(CANARY)
        (sb.hooks.parent / "post-compact-context.md").write_text(CANARY)
        code, out = run_hook(sb, json.dumps({"source": "compact"}))
    check("compact exit", code == 0, str(code))
    check("compact not injected by this script", CANARY not in out, out)


def test_tool_availability_and_lizard_present() -> None:
    with sandbox(lizard=True) as sb:
        code, out = run_hook(sb)
        lizard_line = f"  lizard: {sb.hooks / '.venv' / 'bin' / 'lizard'}"
    check("tools exit", code == 0, str(code))
    check("tools header", "Tool availability:" in out, out)
    check("tools git line", "  git: " in out, out)
    check("lizard present line", lizard_line in out, out)
    check("no setup when lizard present", SETUP_MARK not in out, out)


def test_lizard_setup_success_and_failure() -> None:
    with sandbox(lizard=False, setup_exit=0) as sb:
        code, out = run_hook(sb)
    check("setup ok exit", code == 0, str(code))
    check("setup ok announced", SETUP_MARK in out, out)
    check("setup ok no warning", "lizard setup failed" not in out, out)
    with sandbox(lizard=False, setup_exit=3) as sb:
        code, out = run_hook(sb)
    check("setup fail exit stays 0", code == 0, str(code))
    check("setup fail warning",
          "WARNING: lizard setup failed (exit 3)" in out, out)


def write_profiles(sb: Sandbox, live: str | None, auto: str | None) -> None:
    claude_dir = sb.project / ".claude"
    claude_dir.mkdir()
    if live is not None:
        (claude_dir / "settings.json").write_text(live)
    if auto is not None:
        (claude_dir / "settings.autonomous.json").write_text(auto)


def test_privilege_elevation_detector() -> None:
    cases = {
        "identical": ('{"a":1}', '{"a":1}', True),
        "differing": ('{"a":1}', '{"a":2}', False),
        "autonomous profile absent": ('{"a":1}', None, False),
        "live settings absent": (None, '{"a":1}', False),
    }
    for label, (live, auto, expect) in cases.items():
        with sandbox() as sb:
            write_profiles(sb, live, auto)
            code, out = run_hook(sb)
        check(f"elevation ({label}) exit", code == 0, str(code))
        check(f"elevation ({label})", (ELEVATION_MARK in out) == expect, out)
    with sandbox() as sb:
        write_profiles(sb, '{"a":1}', '{"a":1}')
        _, out = run_hook(sb)
    check("elevation revert hint",
          f"autonomous-toggle.sh off {sb.project}" in out, out)


def test_all() -> None:
    FAILURES.clear()
    test_resume_warning_fires()
    test_resume_warning_suppressed()
    test_compact_source_not_reinjected_here()
    test_tool_availability_and_lizard_present()
    test_lizard_setup_success_and_failure()
    test_privilege_elevation_detector()
    for f in FAILURES:
        print(f"FAIL {f}", file=sys.stderr)
    print(f"test_session_start: {len(FAILURES)} failure(s)")
    assert not FAILURES


if __name__ == "__main__":
    try:
        test_all()
    except AssertionError:
        sys.exit(1)

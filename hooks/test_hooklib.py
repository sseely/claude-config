#!/usr/bin/env python3
"""Exercise hooks/_hooklib.py, hooks/_hooklib.sh and scripts/scrub-hook-logs.py."""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HOOKS_DIR = Path(__file__).resolve().parent
ROOT = HOOKS_DIR.parent
HOOKLIB_SH = HOOKS_DIR / "_hooklib.sh"
SCRUB = ROOT / "scripts" / "scrub-hook-logs.py"
ALLOW_KEYS = {
    "session_id", "agent_id", "agent_type", "cwd", "stop_hook_active",
    "logged_at", "event",
}
DAY = 86400
FAILURES: list[str] = []


def check(name: str, cond: bool, detail: str = "") -> None:
    if not cond:
        FAILURES.append(f"{name}: {detail}")


def sh(script: str, *args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["bash", "-c", f'source "{HOOKLIB_SH}"; {script}', "bash", *args],
        capture_output=True, text=True, timeout=30,
    )


def read_rows(path: Path) -> list[dict]:
    return [json.loads(x) for x in path.read_text().splitlines() if x]


def subagent_payload() -> str:
    return json.dumps({
        "session_id": "s1", "agent_id": "a1", "agent_type": "t", "cwd": "/w",
        "stop_hook_active": False, "transcript_path": "/secret/t.jsonl",
        "last_assistant_message": "token sk-123", "background_tasks": [
            {"id": "x", "command": "curl -H 'Authorization: sk-1'"}],
        "hook_event_name": "SubagentStop",
    })


def load_hooklib_py(log_dir: Path):  # noqa: ANN201
    spec = importlib.util.spec_from_file_location(
        "_hooklib_under_test", HOOKS_DIR / "_hooklib.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    mod.LOG_DIR = log_dir
    return mod


def test_hooklib_py() -> None:
    with tempfile.TemporaryDirectory() as td:
        d = Path(td) / "logs"
        mod = load_hooklib_py(d)
        r1 = mod.log_error("myhook", ValueError("boom"))
        r2 = mod.log_deny("myhook", "nope")
        errs = (d / "myhook.err").read_text().splitlines()
        check("log_error line", len(errs) == 1 and "boom" in errs[0], str(errs))
        rows = read_rows(d / "hook-events.jsonl")
        check("log_deny row", len(rows) == 1 and rows[0]["event"] == "HookDeny"
              and rows[0]["hook"] == "myhook" and rows[0]["reason"] == "nope",
              str(rows))
        check("returns None", r1 is None and r2 is None)
        blocker = Path(td) / "file"
        blocker.write_text("x")
        mod.LOG_DIR = blocker / "sub"  # mkdir under a file -> error
        check("swallow error", mod.log_error("h", ValueError("x")) is None
              and mod.log_deny("h", "r") is None)


def test_payload_and_redaction() -> None:
    r = sh('hook_read_payload; printf "%s" "$HOOK_PAYLOAD"')
    check("read_payload empty stdin", r.stdout == "", r.stdout)
    r = subprocess.run(
        ["bash", "-c", f'source "{HOOKLIB_SH}"; hook_read_payload; '
         'printf "%s" "$HOOK_PAYLOAD"'],
        input='{"a":1}', capture_output=True, text=True, timeout=30)
    check("read_payload fills", r.stdout.strip() == '{"a":1}', r.stdout)
    with tempfile.TemporaryDirectory() as td:
        p = Path(td) / "e.jsonl"
        long_cmd = "x" * 5000
        sh('hook_append_jsonl PreToolUse "$1" "$2"',
           json.dumps({"tool_input": {"command": long_cmd}}), str(p))
        cmd = read_rows(p)[0]["tool_input"]["command"]
        check("command truncated",
              cmd == "x" * 200 + "...<4800 more chars redacted>", cmd[:260])
        p2 = Path(td) / "raw.jsonl"
        sh('hook_append_jsonl Foo "$1" "$2"', "not json", str(p2))
        row = read_rows(p2)[0]
        check("non-json fallback",
              row["event"] == "Foo" and row["raw"] == "not json", str(row))


def test_subagent_allow_list() -> None:
    with tempfile.TemporaryDirectory() as td:
        p = Path(td) / "e.jsonl"
        sh('hook_append_jsonl SubagentStop "$1" "$2"', subagent_payload(),
           str(p))
        sh('hook_append_jsonl Stop "$1" "$2"', subagent_payload(), str(p))
        sub, other = read_rows(p)
        check("allow-list keys", set(sub) == ALLOW_KEYS, str(sorted(sub)))
        check("no sensitive keys", not ({"last_assistant_message",
              "transcript_path", "background_tasks"} & set(sub)))
        check("other events unaffected",
              "last_assistant_message" in other and "background_tasks" in other,
              str(sorted(other)))


def set_age(path: Path, days: int) -> None:
    t = time.time() - days * DAY
    os.utime(path, (t, t))


def test_rotate_retention() -> None:
    with tempfile.TemporaryDirectory() as td:
        d = Path(td)
        live = d / "hook-events.jsonl"
        live.write_text("x" * 100)
        old = d / "hook-events.jsonl.20260101000000"
        new = d / "hook-events.jsonl.20260102000000"
        for f, age in ((old, 15), (new, 13)):
            f.write_text("r")
            set_age(f, age)
        sh('hook_rotate_log "$1" 50', str(live))
        check("old deleted", not old.exists())
        check("new kept", new.exists())
        rotated = [f for f in d.iterdir() if f.name.startswith(live.name + ".2")
                   and f not in (old, new)]
        check("oversized rotates", not live.exists() and len(rotated) == 1,
              str(list(d.iterdir())))
        # optional 4th arg overrides retention
        live.write_text("y")
        sh('hook_rotate_log "$1" 50 30 7', str(live))
        check("retain_days arg", not new.exists())


def build_fixture(logs: Path) -> dict[Path, bytes]:
    logs.mkdir()
    other = json.dumps({"event": "Stop", "last_assistant_message": "keep"})
    full = json.loads(subagent_payload())
    full["event"] = "SubagentStop"
    partial = {"event": "SubagentStop", "session_id": "s",
               "transcript_path": "/t", "logged_at": "L"}
    lines = [json.dumps(full), other, "{malformed", json.dumps(full),
             json.dumps(partial)]
    live = logs / "hook-events.jsonl"
    rot = logs / "hook-events.jsonl.20260101000000"
    live.write_text("\n".join(lines) + "\n")
    rot.write_text("\n".join([lines[0], other]) + "\n")
    return {live: live.read_bytes(), rot: rot.read_bytes()}


def run_scrub(logs: Path, *flags: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        [sys.executable, str(SCRUB), "--logs-dir", str(logs), *flags],
        capture_output=True, text=True, timeout=60)


def test_scrub() -> None:
    with tempfile.TemporaryDirectory() as td:
        logs = Path(td) / "logs"
        before = build_fixture(logs)
        for flags in ((), ("--dry-run",)):
            r = run_scrub(logs, *flags)
            check(f"scrub {flags} rc", r.returncode == 0, r.stderr)
            check(f"scrub {flags} unchanged",
                  all(p.read_bytes() == b for p, b in before.items()))
            check(f"scrub {flags} reports 4 pending", "4 SubagentStop" in r.stdout
                  and "pending" in r.stdout, r.stdout)
        r = run_scrub(logs, "--apply")
        check("apply rc", r.returncode == 0, r.stderr)
        live = logs / "hook-events.jsonl"
        raw = live.read_text().splitlines()
        check("malformed kept verbatim", raw[2] == "{malformed", raw[2])
        check("other event identical", raw[1] == json.dumps(
            {"event": "Stop", "last_assistant_message": "keep"}))
        for i in (0, 3, 4):
            row = json.loads(raw[i])
            check(f"row {i} allow-list", set(row) <= ALLOW_KEYS
                  and row["event"] == "SubagentStop", str(sorted(row)))
        check("row 0 values kept", json.loads(raw[0])["session_id"] == "s1")
        check("no tmp left", not [f for f in logs.iterdir()
                                  if f.name.endswith(".tmp")])
        again = run_scrub(logs, "--apply")
        check("idempotent", "0 rewritten" in again.stdout
              or "rewritten=0" in again.stdout, again.stdout)


def test_git_fixtures_refuse_inherited_git_env() -> None:
    for suite in ("test_check_complexity.py", "test_autonomous_toggle.py"):
        with tempfile.TemporaryDirectory() as tmp:
            proc = subprocess.run(
                [sys.executable, str(HOOKS_DIR / suite)],
                env={**os.environ, "GIT_DIR": f"{tmp}/none"},
                capture_output=True, text=True, timeout=30,
            )
        check(f"{suite} refuses GIT_DIR",
              proc.returncode == 2 and "GIT_DIR is set" in proc.stderr,
              f"rc={proc.returncode} err={proc.stderr[:200]}")


def test_all() -> None:
    FAILURES.clear()
    test_hooklib_py()
    test_payload_and_redaction()
    test_subagent_allow_list()
    test_rotate_retention()
    test_scrub()
    test_git_fixtures_refuse_inherited_git_env()
    for f in FAILURES:
        print(f"FAIL {f}", file=sys.stderr)
    print(f"test_hooklib: {len(FAILURES)} failure(s)")
    assert not FAILURES


if __name__ == "__main__":
    try:
        test_all()
    except AssertionError:
        sys.exit(1)

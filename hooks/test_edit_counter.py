#!/usr/bin/env python3
"""Exercise hooks/edit-counter.py in a throwaway tree (never the real ~/.claude)."""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent


def make_tree() -> tuple[Path, Path, Path]:
    """Return (tmp root, hook script copy, project dir)."""
    root = Path(os.path.realpath(tempfile.mkdtemp(prefix="edit-counter-test-")))
    (root / "hooks").mkdir()
    for name in ("edit-counter.py", "_hooklib.py"):
        shutil.copy(HERE / name, root / "hooks" / name)
    proj = root / "proj"
    (proj / ".claude").mkdir(parents=True)
    return root, root / "hooks" / "edit-counter.py", proj


def run(script: Path, proj: Path, file_path: object = "a.py", *,
        tool: str = "Edit", raw: str | None = None) -> tuple[int, str, str]:
    event = {"tool_name": tool, "cwd": str(proj),
             "tool_input": {"file_path": file_path}}
    env = {k: v for k, v in os.environ.items() if k != "CLAUDE_PROJECT_DIR"}
    p = subprocess.run([sys.executable, str(script)],
                       input=json.dumps(event) if raw is None else raw,
                       capture_output=True, text=True, env=env, timeout=10)
    return p.returncode, p.stdout, p.stderr


def state_file(root: Path, proj: Path) -> Path:
    digest = hashlib.sha1(os.path.realpath(proj).encode()).hexdigest()
    return root / ".runtime" / "edit-counts" / f"{digest}.json"


def warning_text(out: str) -> str:
    body = json.loads(out)["hookSpecificOutput"]
    assert body["hookEventName"] == "PostToolUse", body
    assert "decision" not in json.loads(out), out
    return body["additionalContext"]


def case_no_marker() -> None:
    root, script, proj = make_tree()
    for _ in range(3):
        assert run(script, proj) == (0, "", "")
    assert not (root / ".runtime").exists()


def case_marker_warns_from_third() -> None:
    root, script, proj = make_tree()
    (proj / ".claude" / "mission-active").touch()
    for _ in range(2):
        assert run(script, proj) == (0, "", "")
    code, out, _ = run(script, proj)
    text = warning_text(out)
    assert code == 0 and "a.py" in text and "3" in text, text
    assert "STOP condition 2" in text and "diagnosis artifact" in text, text
    code, out, _ = run(script, proj)
    assert code == 0 and "4" in warning_text(out)
    assert json.loads(state_file(root, proj).read_text()) == {"a.py": 4}


def case_per_file() -> None:
    root, script, proj = make_tree()
    (proj / ".claude" / "mission-active").touch()
    for name in ("a.py", "b.py", "a.py", "b.py"):
        assert run(script, proj, name) == (0, "", "")
    assert json.loads(state_file(root, proj).read_text()) == {"a.py": 2, "b.py": 2}


def case_marker_removed_cleans_state() -> None:
    root, script, proj = make_tree()
    marker = proj / ".claude" / "mission-active"
    marker.touch()
    run(script, proj)
    assert state_file(root, proj).exists()
    marker.unlink()
    assert run(script, proj) == (0, "", "")
    assert not state_file(root, proj).exists()


def case_never_raises() -> None:
    root, script, proj = make_tree()
    (proj / ".claude" / "mission-active").touch()
    raws = ["", '{"tool_name": "Edit"', "{}", "[]", "null",
            json.dumps({"tool_name": "Edit", "cwd": str(proj)}),
            json.dumps({"tool_name": "Edit", "cwd": str(proj), "tool_input": "x"}),
            json.dumps({"tool_name": "Edit", "cwd": str(proj),
                        "tool_input": {"file_path": None}})]
    for raw in raws:
        code, out, _ = run(script, proj, raw=raw)
        assert code == 0 and "Traceback" not in out and out == "", (raw, code, out)
    (root / ".runtime").write_text("not a dir")  # state dir cannot be created
    code, out, _ = run(script, proj)
    assert code == 0 and "Traceback" not in out, (code, out)


def case_non_edit_tool_ignored() -> None:
    root, script, proj = make_tree()
    (proj / ".claude" / "mission-active").touch()
    for _ in range(4):
        assert run(script, proj, tool="Bash") == (0, "", "")
    assert not (root / ".runtime").exists()


def test_all() -> None:
    cases = [case_no_marker, case_marker_warns_from_third, case_per_file,
             case_marker_removed_cleans_state, case_never_raises,
             case_non_edit_tool_ignored]
    for case in cases:
        case()
        print(f"  PASS  {case.__name__}")
    print(f"all {len(cases)} cases passed")


if __name__ == "__main__":
    test_all()

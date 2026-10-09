#!/usr/bin/env python3
"""PostToolUse hook: warn when one file is edited 3+ times during a mission.

Enforces the autonomous STOP-condition "same location edited 3 times" (D7).
Active only while `<project>/.claude/mission-active` exists. Counts edits per
file in `$CLAUDE_DIR/.runtime/edit-counts/<sha1(project)>.json`. Never blocks:
the only output is a PostToolUse `additionalContext` warning, and the process
always exits 0.

on-call: if warnings fire with no mission running, a stale
.claude/mission-active exists — run hooks/autonomous-toggle.sh off <dir> or
delete the marker; delete .runtime/edit-counts/<sha1>.json to reset counts.
Runbook: this comment.
"""
import hashlib
import json
import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _hooklib import log_error  # noqa: E402

HOOK_NAME = "edit-counter"
CLAUDE_DIR = Path(__file__).resolve().parent.parent
COUNTS_DIR = CLAUDE_DIR / ".runtime" / "edit-counts"
MARKER_REL = Path(".claude") / "mission-active"
EDIT_TOOLS = frozenset({"Write", "Edit", "MultiEdit"})
WARN_AT = 3


def project_dir(event: dict) -> str:
    """Payload cwd, else CLAUDE_PROJECT_DIR, else getcwd — as a real path."""
    cwd = event.get("cwd")
    base = cwd if isinstance(cwd, str) and cwd else (
        os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd())
    return os.path.realpath(base)


def marker_active(project: str) -> bool:
    return (Path(project) / MARKER_REL).is_file()


def state_path(project: str) -> Path:
    return COUNTS_DIR / f"{hashlib.sha1(project.encode()).hexdigest()}.json"


def bump(counts: dict, file_path: str) -> int:
    """Increment and return the count for file_path (mutates counts)."""
    counts[file_path] = int(counts.get(file_path, 0)) + 1
    return counts[file_path]


def build_warning(file_path: str, n: int) -> str:
    return (
        f"{file_path} has been edited {n} times this mission (count: {n}). "
        "STOP condition 2: if the same check still fails, stop editing and "
        "log the diagnosis artifact (mechanism, origin, causal chain, ruled out)."
    )


def load_counts(path: Path) -> dict:
    try:
        data = json.loads(path.read_text())
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def save_counts(path: Path, counts: dict) -> None:
    """Atomic write: tmp file in the same dir, then os.replace."""
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, suffix=".tmp")
    with os.fdopen(fd, "w") as f:
        json.dump(counts, f)
    os.replace(tmp, path)


def edited_file(event: object) -> str | None:
    """file_path of a Write/Edit/MultiEdit event, else None."""
    if not isinstance(event, dict) or event.get("tool_name") not in EDIT_TOOLS:
        return None
    tool_input = event.get("tool_input")
    file_path = tool_input.get("file_path") if isinstance(tool_input, dict) else None
    return file_path if isinstance(file_path, str) and file_path else None


def handle(event: object) -> None:
    file_path = edited_file(event)
    if file_path is None:
        return
    project = project_dir(event)
    path = state_path(project)
    if not marker_active(project):
        path.unlink(missing_ok=True)  # stale-state cleanup
        return
    counts = load_counts(path)
    n = bump(counts, file_path)
    save_counts(path, counts)
    if n >= WARN_AT:
        json.dump({"hookSpecificOutput": {
            "hookEventName": "PostToolUse",
            "additionalContext": build_warning(file_path, n),
        }}, sys.stdout)


def main() -> None:
    try:
        handle(json.load(sys.stdin))
    except Exception as e:  # fail open: never disrupt an edit
        log_error(HOOK_NAME, e)


if __name__ == "__main__":
    main()
    sys.exit(0)

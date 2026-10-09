#!/usr/bin/env python3
"""One-shot scrub of SubagentStop rows in logs/hook-events.jsonl* (D14/S-007).

Rewrites every SubagentStop row to the allow-list below. Default and
--dry-run change nothing and report how many rows are pending; --apply
rewrites files atomically (tmp file + os.replace). IRREVERSIBLE: removed
fields are not backed up (a backup would keep the sensitive content).

Mirrors SUBAGENT_STOP_ALLOW in hooks/_hooklib.sh (hook_append_jsonl) plus the
`event` and `logged_at` tags that function adds; keep the two in sync.
"""
import argparse
import json
import os
import sys
from pathlib import Path

SUBAGENT_EVENT = "SubagentStop"
ALLOW_KEYS = (
    "session_id", "agent_id", "agent_type", "cwd", "stop_hook_active",
    "logged_at", "event",
)
DEFAULT_LOGS_DIR = Path(__file__).resolve().parent.parent / "logs"
LIVE_NAME = "hook-events.jsonl"


def scrub_line(line: str) -> str:
    """Return the allow-listed form of a SubagentStop row, else line verbatim."""
    try:
        row = json.loads(line)
    except ValueError:
        return line
    if not isinstance(row, dict) or row.get("event") != SUBAGENT_EVENT:
        return line
    kept = {k: row[k] for k in ALLOW_KEYS if k in row}
    if kept == row:
        return line
    return json.dumps(kept, separators=(",", ":"))


def scrub_file(path: Path, apply: bool) -> tuple[int, int, int, int]:
    """Return (scanned, rewritten, bytes_before, bytes_after) for one file."""
    raw = path.read_bytes()
    text = raw.decode("utf-8", errors="surrogateescape")
    out: list[str] = []
    rewritten = 0
    lines = text.split("\n")
    for line in lines:
        new = scrub_line(line) if line else line
        if new != line:
            rewritten += 1
        out.append(new)
    result = "\n".join(out).encode("utf-8", errors="surrogateescape")
    if apply and rewritten:
        tmp = path.with_name(path.name + ".scrub.tmp")
        tmp.write_bytes(result)
        os.replace(tmp, path)
    return len([x for x in lines if x]), rewritten, len(raw), len(result)


def log_files(logs_dir: Path) -> list[Path]:
    rotated = sorted(logs_dir.glob(f"{LIVE_NAME}.[0-9]*"))
    live = logs_dir / LIVE_NAME
    return ([live] if live.is_file() else []) + [
        p for p in rotated if p.is_file()]


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--logs-dir", type=Path, default=DEFAULT_LOGS_DIR)
    mode = ap.add_mutually_exclusive_group()
    mode.add_argument("--dry-run", action="store_true",
                      help="report only (default)")
    mode.add_argument("--apply", action="store_true",
                      help="rewrite files (irreversible)")
    args = ap.parse_args(argv)
    total_rows = total_saved = 0
    for path in log_files(args.logs_dir):
        scanned, rewritten, before, after = scrub_file(path, args.apply)
        total_rows += rewritten
        total_saved += before - after
        print(f"{path.name}: scanned={scanned} rewritten={rewritten} "
              f"bytes_before={before} bytes_after={after} "
              f"bytes_saved={before - after}")
    if args.apply:
        print(f"total: rewritten={total_rows} bytes_saved={total_saved}")
    else:
        print(f"total: {total_rows} SubagentStop rows pending "
              f"(would save {total_saved} bytes); rerun with --apply")
    return 0


if __name__ == "__main__":
    sys.exit(main())

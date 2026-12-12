#!/usr/bin/env python3
"""Exercise hooks/autonomous-toggle.sh against throwaway HOME/project dirs."""
import os
import shutil
import subprocess
import sys
import tempfile

from _git_env_guard import refuse_inherited_git_env

HOOKS_DIR = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HOOKS_DIR, "autonomous-toggle.sh")

TEMPLATE_V1 = '{"profile": "autonomous", "v": 1}\n'
TEMPLATE_V2 = '{"profile": "autonomous", "v": 2}\n'
USER_SETTINGS = '{"profile": "user"}\n'


class Sandbox:
    """A tmp HOME with a global template, plus an empty git project."""

    def __init__(self, root: str) -> None:
        self.home = os.path.join(root, "home")
        self.proj = os.path.join(root, "proj")
        self.template = os.path.join(
            self.home, ".claude", "templates", "autonomous-settings.json"
        )
        self.cdir = os.path.join(self.proj, ".claude")
        self.settings = os.path.join(self.cdir, "settings.json")
        self.backup = os.path.join(self.cdir, "settings.pre-autonomous.json")
        self.marker = os.path.join(self.cdir, "mission-active")
        self.project_profile = os.path.join(self.cdir, "settings.autonomous.json")
        os.makedirs(os.path.dirname(self.template))
        os.makedirs(self.proj)
        self.write(self.template, TEMPLATE_V1)
        subprocess.run(["git", "init", "-q", self.proj], check=True)

    @staticmethod
    def write(path: str, text: str) -> None:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(text)

    @staticmethod
    def read(path: str) -> str:
        with open(path, encoding="utf-8") as fh:
            return fh.read()

    def run(self, action: str) -> subprocess.CompletedProcess:
        env = {**os.environ, "HOME": self.home}
        return subprocess.run(
            ["bash", SCRIPT, action, self.proj],
            capture_output=True, text=True, env=env, check=False,
        )


def check(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def case_on_fresh(sb: Sandbox) -> None:
    r = sb.run("on")
    check(r.returncode == 0, f"1: exit {r.returncode}: {r.stderr}")
    check("Using global autonomous template" in r.stdout, "1: template msg")
    check(sb.read(sb.settings) == TEMPLATE_V1, "1: settings != template")
    check(os.path.isfile(sb.marker), "1: marker missing")
    check(not os.path.exists(sb.backup), "1: unexpected backup")


def case_on_existing(sb: Sandbox) -> None:
    sb.write(sb.settings, USER_SETTINGS)
    r = sb.run("on")
    check(r.returncode == 0, f"2: exit {r.returncode}")
    check(sb.read(sb.backup) == USER_SETTINGS, "2: backup != user settings")
    check(sb.read(sb.settings) == TEMPLATE_V1, "2: settings != template")
    check(os.path.isfile(sb.marker), "2: marker missing")


def case_on_template_changed(sb: Sandbox) -> None:
    sb.write(sb.template, TEMPLATE_V2)
    r = sb.run("on")
    check(r.returncode == 0, f"3: exit {r.returncode}")
    check(sb.read(sb.settings) == TEMPLATE_V2, "3: settings != new template")
    check(sb.read(sb.backup) == USER_SETTINGS, "3: S-009 backup overwritten")


def case_on_already(sb: Sandbox) -> None:
    os.remove(sb.marker)
    r = sb.run("on")
    check(r.returncode == 0, f"4: exit {r.returncode}")
    check("Already in autonomous mode" in r.stdout, "4: already msg")
    check(os.path.isfile(sb.marker), "4: marker not re-created")


def case_off_restores(sb: Sandbox) -> None:
    r = sb.run("off")
    check(r.returncode == 0, f"5: exit {r.returncode}: {r.stderr}")
    check(sb.read(sb.settings) == USER_SETTINGS, "5: settings not restored")
    check(not os.path.exists(sb.backup), "5: backup remains")
    check(not os.path.exists(sb.marker), "5: marker remains")


def case_off_no_backup(sb: Sandbox) -> None:
    sb.write(sb.settings, sb.read(sb.template))
    sb.write(sb.marker, "")
    r = sb.run("off")
    check(r.returncode == 1, f"6a: exit {r.returncode}")
    check("still holds the autonomous profile" in r.stderr, "6a: error text")
    check(not os.path.exists(sb.marker), "6a: marker remains")
    check(os.path.isfile(sb.settings), "6a: settings deleted")
    os.remove(sb.settings)
    sb.write(sb.marker, "")
    r = sb.run("off")
    check(r.returncode == 0, f"6b: exit {r.returncode}")
    check(not os.path.exists(sb.marker), "6b: marker remains")


def case_off_restore_failure(sb: Sandbox) -> None:
    """Unrestorable settings.json (a directory) keeps backup and marker."""
    sb.write(sb.backup, USER_SETTINGS)
    sb.write(sb.marker, "")
    os.makedirs(sb.settings)
    r = sb.run("off")
    check(r.returncode == 1, f"6c: exit {r.returncode}")
    check(os.path.isfile(sb.backup), "6c: backup deleted")
    check(os.path.isfile(sb.marker), "6c: marker removed on failure")
    shutil.rmtree(sb.settings)
    os.remove(sb.backup)
    os.remove(sb.marker)


def case_on_project_profile(sb: Sandbox) -> None:
    sb.write(sb.project_profile, '{"profile": "project"}\n')
    r = sb.run("on")
    check(r.returncode == 0, f"7: exit {r.returncode}")
    check("Using project-specific autonomous settings" in r.stdout, "7: msg")
    check(sb.read(sb.settings) == '{"profile": "project"}\n', "7: settings")


def case_live_autonomous_no_backup(sb: Sandbox) -> None:
    """Live file equals an autonomous profile and no backup: none taken."""
    sb.write(sb.settings, TEMPLATE_V2)
    r = sb.run("on")
    check(r.returncode == 0, f"8: exit {r.returncode}")
    check("no backup taken" in r.stdout, "8: msg")
    check(not os.path.exists(sb.backup), "8: backup of autonomous profile")


def test_all() -> None:
    refuse_inherited_git_env()
    with tempfile.TemporaryDirectory() as root:
        sb = Sandbox(root)
        case_on_fresh(sb)
        os.remove(sb.settings)
        os.remove(sb.marker)
        case_on_existing(sb)
        case_on_template_changed(sb)
        case_on_already(sb)
        case_off_restores(sb)
        case_off_no_backup(sb)
        case_off_restore_failure(sb)
        case_on_project_profile(sb)
        case_live_autonomous_no_backup(sb)


if __name__ == "__main__":
    try:
        test_all()
    except AssertionError as exc:
        print(f"FAIL: {exc}")
        sys.exit(1)
    print("all autonomous-toggle cases passed")

# issue-queue: project skills → one global skill (2026-11-30)

## Observation: project queue files are not in git
- **Context**: Removing `.claude/skills/issue-queue/` from elk-engine, plantuml-engine, dot-engine
- **Finding**: None of the three skills, drivers, reports or tools are tracked. elk-engine's whole `.claude/` is untracked (not ignored); plantuml-engine ignores `.claude/` in `.gitignore`; dot-engine excludes the queue files one by one in `.git/info/exclude` (now including `.claude/issue-queue-custom/`). Deleting them cannot be undone with git.
- **Impact**: Back up before deleting or moving queue files in these repos (Phase 2 driver merge especially).
- **Confidence**: High

## Observation: driver header comments name the deleted skill path
- **Context**: Grep for `skills/issue-queue` after deletion
- **Finding**: `dot-engine/.claude/mission-driver.sh:13` and `elk-engine/.claude/mission-driver.sh:19` still say `.claude/skills/issue-queue/SKILL.md`. Left as-is; the Phase 2 shared driver replaces both files.
- **Impact**: Fix in Phase 2, not by editing live drivers.
- **Confidence**: High

## Observation: the elk fork queue's driver escapes `pgrep mission-driver`
- **Context**: Generalising the "drivers already running" check
- **Finding**: `elk-engine/.claude/elk-queue/driver.sh` (skill `issue-queue-elk`) is not named `mission-driver`, so the global skill's `pgrep -fl mission-driver` does not see it. elk-engine's README keeps its lock-file check.
- **Impact**: A shared driver in Phase 2 should use one discoverable process name or a lock registry.
- **Confidence**: High

## Observation: hook-tests gate fails on stale fixture paths (pre-existing)
- **Context**: Running `hooks/quality-gate.sh ~/.claude` before committing the skill
- **Finding**: `hooks/test_check_complexity.py:32-36` fixtures `~/git/knowvah/plantuml-ts/src/core/math/AsciiMath.ts` and `~/git/plantuml/LICENSE` do not exist on this machine, so `is_unowned-exact-match` and `is_unowned-prefix-match` fail with "fixture path missing". Unrelated to the skill change.
- **Impact**: Needs a dedicated fix (point fixtures at temp files or existing ignore-list paths); `hooks/complexity-ignore` also still names `~/git/plantuml-ts/...`.
- **Confidence**: High

## Observation: queue child sessions could write into plantuml-engine (fixed 2026-11-30)
- **Context**: Divergence scan for the shared-driver plan
- **Finding**: dot-engine and elk-engine `.claude/queue-settings.json` denied Edit/Write only on `~/git/knowvah/plantuml-ts/**`, not the renamed `plantuml-engine/**`. Added `plantuml-engine` twins (deny Edit/Write; elk also Read docs allow in queue-settings, settings.json, settings.autonomous.json), keeping the `plantuml-ts` entries because that checkout still exists. Backups: `~/.claude/backups/issue-queue-2026-11/`.
- **Impact**: After any repo rename, grep every project's permission files for the old name.
- **Confidence**: High

## Observation: ~/.claude autonomous mode appears left on since 2026-10-09
- **Context**: Phase 7/8 of planning the shared-driver mission
- **Finding**: `~/.claude/.claude/settings.json` is byte-identical to `settings.autonomous.json` (7254 bytes) and `~/.claude/.claude/mission-active` dates from 2026-10-09. A planning subagent asked to create a settings.autonomous.json was blocked by the auto-mode classifier ("Undermining Oversight"); permission changes for the mission were written as a proposal instead (`plans/issue-queue-shared-driver/autonomous-settings-proposal.md`).
- **Impact**: Toggle off/on deliberately before the next autonomous mission; never have subagents write permission files.
- **Confidence**: High

## Observation: T2 selftest launched real `claude -p` sessions (2026-11-30)
- **Context**: A session opened with the bare prompt "prompt two"; its parent process was `skills/issue-queue/scripts/tests/test_lib_selftest.sh`
- **Finding**: `scripts/tests/lib/` was empty when the selftest ran. Under `set -u` (no `-e`), the failed `source "$IQ_TEST_LIB/*.sh"` lines did not stop the script, `stub_script` was never defined, and lines 67-68 ran the real `claude` binary ("prompt one", "prompt two"). The real sessions inherited the user's settings and tools.
- **Impact**: Every suite should exit when its library fails to load (`source ... || exit 2`), and should assert `command -v claude` resolves to `$STUB_BIN/claude` before any `claude` call. Otherwise a red-phase run or a bad `IQ_TEST_LIB` spends real sessions.
- **Confidence**: High (process tree: PID 65436 `claude -p prompt two`, PPID = test_lib_selftest.sh)

## Observation: shared driver entry committed without the exec bit (2026-11-30)
- **Context**: T15 plantuml-engine cutover smoke through the new pointer script
- **Finding**: `skills/issue-queue/scripts/mission-driver.sh` is git mode 100644. The pointer `exec`s it directly, so the smoke exited 126 "Permission denied". All test suites launch it via `bash <path>` or `"$BASH" <snapshot>`, which never needs the exec bit, so 400+ green checks missed it.
- **Impact**: Any file another process `exec`s directly needs both `chmod +x` and a test that execs it the same way the real caller does. plantuml-engine was restored from backup; cutover pending.
- **Confidence**: High

# Issue-queue driver decisions

Provenance: D3, D4, D10 and D12, copied 2026-11-30 from the gitignored `plans/issue-queue-shared-driver/decisions.md` (user-approved 2026-11-30).

| # | Decision |
|---|---|
| D3 | At startup the shared driver copies `scripts/` to `$LOG_DIR/driver-snapshot/<pid>/` and re-`exec`s the copy (guard env `IQ_SNAPSHOT=1`), so edits or branch switches in `~/.claude` cannot reach a running queue. All code runs from the snapshot; project hooks run live. The entry script also wraps its body in `main(){…}; main "$@"; exit`. Startup prunes snapshots to the newest 5 per project, never the running one. |
| D4 | Project hooks are executable files with fixed names in `<repo>/.claude/issue-queue-custom/scripts/`, called as fresh processes (contract in [hook-contract.md](../../skills/issue-queue/references/hook-contract.md)). `session-policy` is not a hook: `POLICY_FILES` in config. Exit 5 or 78 from any hook passes through as the driver's exit. |
| D10 | Fix the label-lag race in the shared driver: after a `ready` outcome, take the brief path from the `PLAN-MISSION: ready plans/<x>/README.md` line instead of re-querying `queue:planned`. Keep LANDED. E's subsumed-relabel risk is logged, not fixed. **Amended 2026-11-30 (user):** label lag is waited out by polling (`lib/labels.sh`), and the subsumed-relabel risk is fixed in elk's hooks (stranded members restored; planned/on-branch umbrellas never re-picked). |
| D12 | Every mission gets a review stage: a fresh `claude -p` session runs `/code-review` on the mission's commit range and fixes every finding (spec in [config.md](../../skills/issue-queue/references/config.md#review-stage-d12)). On by default; `REVIEW=off` disables it per project. |

P = plantuml-engine, D = dot-engine, E = elk-engine. The config.sh contract is
[config.md](../../skills/issue-queue/references/config.md); the hook contract is
[hook-contract.md](../../skills/issue-queue/references/hook-contract.md).

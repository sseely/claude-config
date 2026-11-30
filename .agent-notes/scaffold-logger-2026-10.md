## Observation: compliance-setup imports a logger no step writes
- **Context**: T34 (code-review-tasks-2026-10-08, batch 5b) added observability log() calls to compliance-setup's routes_sbom.ts.
- **Finding**: compliance-setup/SKILL.md has no step that writes `src/logger.ts`, yet routes_me.ts:6, sbom_cron.ts:12, services_audit.ts:7 and routes_sbom.ts:4 import `../logger`. routes_sbom.ts gained 2 new log() calls (warn "sbom rate limited", error on transaction failure); payments-setup routes_payments.ts gained snake_case grant/async log() calls (T33).
- **Impact**: T39 (shared scaffold logger, S-126) must add the logger-writing step and migrate these new call sites.
- **Confidence**: High

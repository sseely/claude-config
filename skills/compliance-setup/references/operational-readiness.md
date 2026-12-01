# Operational Readiness

Moved from compliance-setup SKILL.md (P3-99). Copy the relevant lines into the
project's runbook or service docs during Step 7's summary.

**SLI examples:**
- Consent endpoint success rate: % of POST /api/me/consent calls returning 2xx
- Data export success rate: % of GET /api/me/export calls returning 200 with the inline JSON payload
- Account deletion processing rate: % of scheduled cleanup jobs completing without error

**Key failure modes:**
- Export query fails (an ADAPT table in `buildExportPayload` missing or renamed) → GET /api/me/export returns 5xx; detected by the export 5xx rate; mitigation: align the `buildExportPayload` queries with the schema
- SBOM generation cron fails → requests never fulfilled; detected by sbom_requests rows stuck in pending state > 24h, or rows reaching `failed` after 3 attempts (`sbom delivery failed permanently` log); mitigation: check cron binding in wrangler.toml and SendGrid status, then reset `status = 'pending', attempt_count = 0` on the affected rows
- Consent flag not persisted → users re-prompted on every session; detected by repeated consent events per user; mitigation: verify DB write in handlePostConsent

**Rollback classification:** Mixed — consent/export/feedback routes are reversible. Account deletion (Step 3f) is irreversible once executed — deleted user data cannot be recovered. See IRREVERSIBLE note at Step 3f.

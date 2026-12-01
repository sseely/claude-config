# payments-setup — Operational Readiness

Moved from SKILL.md (P3-99). Copy what applies into the project's runbook.

**SLI examples:**
- Checkout session creation rate and error rate (Stripe API calls per minute, % failures)
- Webhook processing success rate: % of Stripe webhook events acknowledged with 200
- Pack activation latency: p95 time from webhook receipt to DB row confirmed

**Key failure modes:**
- Stripe webhook delivery fails → packs never activated; detected by webhook error rate in Stripe dashboard; mitigation: check webhook endpoint health, verify signing secret
- Delayed payment (bank debit) completes `unpaid` → no credit until `async_payment_succeeded`; if that payment then fails (`async_payment_failed`, logged `warn`), no credit is ever granted — by design; detected by an `awaiting async payment` log with no later `checkout credits granted` for the same `stripe_session_id`; mitigation: confirm the endpoint subscribes to both async events, replay from the Stripe dashboard (idempotent)
- Stripe API slow/unavailable on `/api/buy` → 502 after a 10 s timeout and 2 SDK retries (same idempotency key); detected by checkout creation error rate; mitigation: check Stripe status, retry is safe
- Duplicate webhook → double-activation; detected by duplicate session_packs rows; mitigation: ON CONFLICT DO NOTHING already implemented — check idempotency key scope
- DB write fails after Stripe charge → user charged but no pack; detected by mismatched Stripe payments vs session_packs count; mitigation: replay webhook from Stripe dashboard

**Rollback classification:** Reversible with migration — removing Stripe integration requires disabling payment routes; existing session_packs rows are inert but harmless if left.

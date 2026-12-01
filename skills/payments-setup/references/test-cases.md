# payments-setup — required test cases

Moved from SKILL.md Step 15b (P3-99). The templates
`backend/routes_payments.test.ts` and `backend/routes_coupons.test.ts`
implement these; keep every case when adapting them.

`routes_payments.test.ts` covers, at minimum:
- **Happy-path test**: simulate a `checkout.session.completed` webhook with
  `payment_status: 'paid'` — assert `session_packs` row created.
- **Unpaid completion**: `checkout.session.completed` with
  `payment_status: 'unpaid'` — assert 200 and no row.
- **Async success**: `checkout.session.async_payment_succeeded` delivered
  twice — assert exactly one row.
- **Async failure**: `checkout.session.async_payment_failed` — assert no row
  and a `warn` log.
- **Idempotency test**: send the same webhook event twice — assert only one
  `session_packs` row exists (ON CONFLICT DO NOTHING).
- **Buy idempotency**: two `handleBuyPack` calls with the same
  `Idempotency-Key` pass the same `idempotencyKey` to Stripe; different keys
  pass different ones.
- **Auth rejection test**: call a payment endpoint without a session —
  assert 401.
- **Tampered signature test**: send the webhook with a missing or invalid
  `stripe-signature` header — assert 400.

`routes_coupons.test.ts` covers, at minimum:
- **Redeem happy path**: a valid, unexpired, under-capacity coupon redeems
  successfully.
- **Expired coupon**: redeeming a coupon past `expires_at` returns 410.
- **Already-redeemed**: the same user redeeming a coupon twice returns 409.
- **Non-admin guard**: a non-admin user calling `/api/admin/coupons` returns
  403.
- **No code in logs**: on redeem and on issue, no console line contains the
  coupon code; the log entry carries `coupon_id` and `user_id` as
  `idForLog(...)` prefixes.

// Route-level tests for the scaffolded payment routes.
// ADAPT: update the import paths below once merged into your project's
// test/ directory — this file assumes it lives at the same depth as
// testing-setup's test/helpers/db.ts (e.g. test/routes/payments.test.ts).
import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import Stripe from 'stripe';
import { env } from 'cloudflare:test';
import { truncateAll, createUser, query } from '../helpers/db';
import { handleBuyPack, handleStripeWebhook } from '../../src/routes/payments';
import { requireAuth } from '../../src/middleware/auth';

function webhookRequest(payload: string, signature: string): Request {
  return new Request('http://localhost/stripe/webhook', {
    method: 'POST',
    headers: { 'stripe-signature': signature },
    body: payload,
  });
}

type CheckoutEventType =
  | 'checkout.session.completed'
  | 'checkout.session.async_payment_succeeded'
  | 'checkout.session.async_payment_failed';

function checkoutEventPayload(
  type: CheckoutEventType, sessionId: string, userId: string, paymentStatus = 'paid'
): string {
  return JSON.stringify({
    id:     'evt_test',
    object: 'event',
    type,
    data:   { object: {
      id: sessionId, payment_status: paymentStatus, metadata: { user_id: userId, pack: 'single' },
    } },
  });
}

function checkoutCompletedPayload(sessionId: string, userId: string, paymentStatus = 'paid'): string {
  return checkoutEventPayload('checkout.session.completed', sessionId, userId, paymentStatus);
}

function signedWebhookRequest(payload: string): Request {
  const signature = Stripe.webhooks.generateTestHeaderString({
    payload, secret: env.STRIPE_WEBHOOK_SECRET,
  });
  return webhookRequest(payload, signature);
}

async function packRows(userId: string) {
  const { rows } = await query('SELECT * FROM session_packs WHERE user_id = $1', [userId]);
  return rows;
}

describe('POST /stripe/webhook', () => {
  beforeEach(async () => {
    await truncateAll();
  });

  it('creates a session_packs row for a paid checkout.session.completed event', async () => {
    const user = await createUser();
    const payload = checkoutCompletedPayload('cs_test_happy', user.id, 'paid');

    const res = await handleStripeWebhook(signedWebhookRequest(payload), env);

    expect(res.status).toBe(200);
    expect(await packRows(user.id)).toHaveLength(1);
  });

  it('does not duplicate the row when the same event is delivered twice', async () => {
    const user = await createUser();
    const payload = checkoutCompletedPayload('cs_test_idempotent', user.id);
    const signature = Stripe.webhooks.generateTestHeaderString({
      payload, secret: env.STRIPE_WEBHOOK_SECRET,
    });

    await handleStripeWebhook(webhookRequest(payload, signature), env);
    await handleStripeWebhook(webhookRequest(payload, signature), env);

    const { rows } = await query('SELECT * FROM session_packs WHERE user_id = $1', [user.id]);
    expect(rows).toHaveLength(1);
  });

  it('does not grant credits when checkout completes with payment_status unpaid', async () => {
    const user = await createUser();
    const payload = checkoutCompletedPayload('cs_test_unpaid', user.id, 'unpaid');

    const res = await handleStripeWebhook(signedWebhookRequest(payload), env);

    expect(res.status).toBe(200);
    expect(await packRows(user.id)).toHaveLength(0);
  });

  it('grants credits once on async_payment_succeeded, even when delivered twice', async () => {
    const user = await createUser();
    const payload = checkoutEventPayload(
      'checkout.session.async_payment_succeeded', 'cs_test_async_ok', user.id
    );

    const first = await handleStripeWebhook(signedWebhookRequest(payload), env);
    const second = await handleStripeWebhook(signedWebhookRequest(payload), env);

    expect([first.status, second.status]).toEqual([200, 200]);
    const rows = await packRows(user.id);
    expect(rows).toHaveLength(1);
    expect(rows[0].sessions_remaining).toBe(1);
  });

  it('does not grant credits and warns on async_payment_failed', async () => {
    const user = await createUser();
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => {});
    const payload = checkoutEventPayload(
      'checkout.session.async_payment_failed', 'cs_test_async_fail', user.id, 'unpaid'
    );

    const res = await handleStripeWebhook(signedWebhookRequest(payload), env);

    expect(res.status).toBe(200);
    expect(await packRows(user.id)).toHaveLength(0);
    expect(warn).toHaveBeenCalledTimes(1);
    expect(JSON.parse(String(warn.mock.calls[0][0]))).toMatchObject({
      level: 'warn', stripe_session_id: 'cs_test_async_fail', granted: false,
    });
    warn.mockRestore();
  });

  it('returns 400 when the stripe-signature header is missing', async () => {
    const payload = checkoutCompletedPayload('cs_test_missing_sig', 'irrelevant-user-id');

    const res = await handleStripeWebhook(webhookRequest(payload, ''), env);

    expect(res.status).toBe(400);
  });

  it('returns 400 when the stripe-signature header is tampered with', async () => {
    const user = await createUser();
    const payload = checkoutCompletedPayload('cs_test_tampered', user.id);
    const signature = Stripe.webhooks.generateTestHeaderString({
      payload, secret: env.STRIPE_WEBHOOK_SECRET,
    });

    const res = await handleStripeWebhook(webhookRequest(payload, `${signature}-tampered`), env);

    expect(res.status).toBe(400);
  });
});

describe('POST /api/buy — auth gate', () => {
  // handleBuyPack takes an already-resolved `user`; per SKILL.md Step 10 the
  // router calls requireAuth first and returns 401 when it resolves to null.
  // Verify that gate's contract directly (F023): requireAuth must resolve to
  // `null`, not an object, for an unauthenticated request.
  it('resolves to null for a request with no session, matching the router 401 gate', async () => {
    const request = new Request('http://localhost/api/buy', { method: 'POST' });

    const user = await requireAuth(request, env);

    expect(user).toBeNull();
  });
});

describe('POST /api/buy — Stripe idempotency key', () => {
  type BuyUser = Parameters<typeof handleBuyPack>[2];
  // Every Stripe client shares one Checkout SessionResource prototype, so a
  // spy on it stubs the client handleBuyPack builds internally.
  const sessionsProto = Object.getPrototypeOf(new Stripe('sk_test_stub').checkout.sessions);
  let create: ReturnType<typeof vi.spyOn>;

  beforeEach(async () => {
    await truncateAll();
    create = vi.spyOn(sessionsProto, 'create').mockResolvedValue(
      { id: 'cs_test_stub', url: 'https://checkout.stripe.test/cs_test_stub' } as never
    );
  });

  afterEach(() => {
    create.mockRestore();
  });

  function buyRequest(idempotencyKey: string): Request {
    return new Request('http://localhost/api/buy', {
      method:  'POST',
      headers: { 'Content-Type': 'application/json', 'Idempotency-Key': idempotencyKey },
      body:    JSON.stringify({ pack: 'single' }),
    });
  }

  function idempotencyKeyOfCall(index: number): unknown {
    return (create.mock.calls[index][1] as { idempotencyKey?: string }).idempotencyKey;
  }

  it('passes the same idempotencyKey for two calls with the same Idempotency-Key', async () => {
    const user = (await createUser()) as unknown as BuyUser;
    const key = crypto.randomUUID();

    await handleBuyPack(buyRequest(key), env, user);
    await handleBuyPack(buyRequest(key), env, user);

    expect(create).toHaveBeenCalledTimes(2);
    expect(idempotencyKeyOfCall(0)).toBe(`buy:${user.id}:single:${key}`);
    expect(idempotencyKeyOfCall(1)).toBe(idempotencyKeyOfCall(0));
  });

  it('passes different idempotencyKeys for different Idempotency-Keys', async () => {
    const user = (await createUser()) as unknown as BuyUser;

    await handleBuyPack(buyRequest(crypto.randomUUID()), env, user);
    await handleBuyPack(buyRequest(crypto.randomUUID()), env, user);

    expect(idempotencyKeyOfCall(0)).not.toBe(idempotencyKeyOfCall(1));
  });
});

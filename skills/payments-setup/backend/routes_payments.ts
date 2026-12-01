// Stripe Checkout session creation and webhook handler.
// ADAPT: update PACKS to match your pricing and session counts.
// ADAPT: update product name in line_items (currently "My App — N Session(s)").
// ADAPT: update success_url and cancel_url to your post-checkout paths.
// ADAPT: remove the stripe-mock simulation block if not using stripe-mock in tests.

import Stripe from 'stripe';
import { createDbClient } from '../db/client';
import { Env, User } from '../types';
import {
  STRIPE_API_VERSION, STRIPE_TIMEOUT_MS, STRIPE_MAX_NETWORK_RETRIES, IDEMPOTENCY_WINDOW_MS,
} from '../constants';
import { createLogger, requestLogger, idForLog, type Logger } from '../logger';

const logger = createLogger('payments');

// ADAPT: update prices and session counts
const PACKS = {
  single: { sessions: 1,  amount_cents: 1400 },
  triple: { sessions: 3,  amount_cents: 3700 },
  ten:    { sessions: 10, amount_cents: 10900 },
} as const;

export type PackKey = keyof typeof PACKS;

function createStripeClient(env: Env): Stripe {
  if (!env.STRIPE_SECRET_KEY) {
    throw new Error('Stripe not configured: STRIPE_SECRET_KEY missing');
  }
  if (env.STRIPE_BASE_URL && env.ENVIRONMENT === 'production') {
    throw new Error('STRIPE_BASE_URL must not be set in production');
  }
  // Bound every Stripe call; SDK retries reuse the request's idempotency key.
  const config: Stripe.StripeConfig = {
    apiVersion:        STRIPE_API_VERSION,
    timeout:           STRIPE_TIMEOUT_MS,
    maxNetworkRetries: STRIPE_MAX_NETWORK_RETRIES,
  };
  if (env.STRIPE_BASE_URL) {
    const url = new URL(env.STRIPE_BASE_URL);
    config.host     = url.hostname;
    config.port     = url.port || (url.protocol === 'http:' ? '80' : '443');
    config.protocol = url.protocol.replace(':', '') as 'http' | 'https';
  }
  return new Stripe(env.STRIPE_SECRET_KEY, config);
}

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_CLIENT_IDEMPOTENCY_KEY_LENGTH = 64;

async function sha256Hex(input: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(input));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** Stripe idempotency key for one buy attempt. Always scoped to user + pack:
 *  Stripe rejects a reused key whose request params differ, so a key must
 *  never span two users or two packs. A valid client `Idempotency-Key` (UUID)
 *  wins; otherwise repeat buys within one IDEMPOTENCY_WINDOW_MS collapse. */
export async function buyIdempotencyKey(
  userId: string, pack: PackKey, clientKey: string | null, nowMs: number
): Promise<string> {
  if (clientKey && clientKey.length <= MAX_CLIENT_IDEMPOTENCY_KEY_LENGTH && UUID_PATTERN.test(clientKey)) {
    return `buy:${userId}:${pack}:${clientKey}`;
  }
  return sha256Hex(`buy:${userId}:${pack}:${Math.floor(nowMs / IDEMPOTENCY_WINDOW_MS)}`);
}

function checkoutSessionParams(
  env: Env, user: User, pack: PackKey
): Stripe.Checkout.SessionCreateParams {
  const packInfo = PACKS[pack];
  const plural = packInfo.sessions > 1 ? 's' : '';
  return {
    mode: 'payment',
    line_items: [
      {
        price_data: {
          currency: 'usd',
          unit_amount: packInfo.amount_cents,
          product_data: {
            // ADAPT: replace "My App" with your product name
            name: `My App — ${packInfo.sessions} Session${plural}`,
            description: `Valid for ${packInfo.sessions} live polling session${plural}. Credits never expire.`,
          },
        },
        quantity: 1,
      },
    ],
    metadata:      { user_id: user.id, pack },
    // ADAPT: update paths if your post-checkout routes differ
    success_url:   `${env.APP_URL}/dashboard?purchase=success`,
    cancel_url:    `${env.APP_URL}/dashboard?purchase=cancelled`,
    customer_email: user.email,
  };
}

// ---------------------------------------------------------------------------
// POST /api/buy — create a Stripe Checkout session
// ---------------------------------------------------------------------------

async function parsePack(request: Request): Promise<PackKey | Response> {
  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return Response.json({ error: 'Invalid request body' }, { status: 400 });
  }

  if (typeof body.pack !== 'string' || !PACKS[body.pack as PackKey]) {
    return Response.json(
      { error: `Invalid pack. Choose: ${Object.keys(PACKS).join(', ')}.` },
      { status: 400 }
    );
  }
  return body.pack as PackKey;
}

export async function handleBuyPack(request: Request, env: Env, user: User): Promise<Response> {
  const pack = await parsePack(request);
  if (pack instanceof Response) return pack;

  let stripe: Stripe;
  try {
    stripe = createStripeClient(env);
  } catch {
    return Response.json({ error: 'Payments not configured' }, { status: 503 });
  }

  const idempotencyKey = await buyIdempotencyKey(
    user.id, pack, request.headers.get('Idempotency-Key'), Date.now()
  );
  let session: Stripe.Checkout.Session;
  try {
    session = await stripe.checkout.sessions.create(
      checkoutSessionParams(env, user, pack), { idempotencyKey }
    );
  } catch {
    return Response.json({ error: 'Payments unavailable' }, { status: 502 });
  }

  // stripe-mock has no hosted checkout UI — simulate purchase directly in tests.
  // ADAPT: remove this block if not using stripe-mock
  if (env.STRIPE_BASE_URL) {
    await grantCredits(env, { sessionId: session.id, userId: user.id, pack });
    return Response.json({ url: `${env.APP_URL}/dashboard?purchase=success` });
  }

  return Response.json({ url: session.url });
}

// ---------------------------------------------------------------------------
// POST /stripe/webhook — grant credits only for paid Checkout Sessions.
// checkout.session.completed grants when payment_status is 'paid'; delayed
// methods complete 'unpaid' and grant on checkout.session.async_payment_succeeded.
// checkout.session.async_payment_failed grants nothing.
// ---------------------------------------------------------------------------

const CHECKOUT_COMPLETED      = 'checkout.session.completed';
const ASYNC_PAYMENT_SUCCEEDED = 'checkout.session.async_payment_succeeded';
const ASYNC_PAYMENT_FAILED    = 'checkout.session.async_payment_failed';
type CheckoutEventType =
  | typeof CHECKOUT_COMPLETED | typeof ASYNC_PAYMENT_SUCCEEDED | typeof ASYNC_PAYMENT_FAILED;

interface CreditGrant { sessionId: string; userId: string; pack: PackKey }

/** Inserts the session_packs row; the unique stripe_checkout_session_id makes
 *  redelivery (and completed + async_payment_succeeded for one session) a no-op. */
async function grantCredits(env: Env, grant: CreditGrant): Promise<void> {
  const packInfo = PACKS[grant.pack];
  const db = createDbClient(env);
  try {
    await db.query(
      `INSERT INTO session_packs
         (user_id, stripe_checkout_session_id, pack_size, amount_cents, sessions_remaining)
       VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (stripe_checkout_session_id) DO NOTHING`,
      [grant.userId, grant.sessionId, packInfo.sessions, packInfo.amount_cents, packInfo.sessions]
    );
  } finally {
    await db.end();
  }
}

async function verifyWebhookEvent(
  request: Request, env: Env, webhookSecret: string
): Promise<Stripe.Event | Response> {
  const stripe = createStripeClient(env);
  const signature = request.headers.get('stripe-signature') ?? '';

  let body: string;
  try {
    body = await request.text();
  } catch {
    return new Response('Failed to read request body', { status: 400 });
  }

  try {
    return await stripe.webhooks.constructEventAsync(body, signature, webhookSecret);
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err);
    const isSignatureError = msg.toLowerCase().includes('signature');
    requestLogger(logger, request).error(
      isSignatureError ? 'Signature validation failed' : 'Webhook error', { error: msg }
    );
    return new Response('Webhook error', { status: isSignatureError ? 400 : 500 });
  }
}

async function handleCheckoutEvent(
  env: Env, eventType: CheckoutEventType, session: Stripe.Checkout.Session, log: Logger
): Promise<Response> {
  const pack = session.metadata?.pack as PackKey;
  const userId = session.metadata?.user_id;
  const fields = {
    event_type: eventType, stripe_session_id: session.id,
    user_id: userId ? idForLog(userId) : undefined, pack,
    payment_status: session.payment_status,
  };
  if (eventType === ASYNC_PAYMENT_FAILED) {
    log.warn('checkout async payment failed', { ...fields, granted: false });
    return Response.json({ received: true });
  }
  if (eventType === CHECKOUT_COMPLETED && session.payment_status !== 'paid') {
    log.info('checkout completed, awaiting async payment', { ...fields, granted: false });
    return Response.json({ received: true });
  }
  if (!PACKS[pack] || !userId) {
    return new Response('Missing metadata', { status: 400 });
  }
  await grantCredits(env, { sessionId: session.id, userId, pack });
  log.info('checkout credits granted', { ...fields, granted: true });
  return Response.json({ received: true });
}

export async function handleStripeWebhook(
  request: Request,
  env: Env,
  ctx?: ExecutionContext
): Promise<Response> {
  if (!env.STRIPE_SECRET_KEY || !env.STRIPE_WEBHOOK_SECRET) {
    return Response.json({ error: 'Payments not configured' }, { status: 503 });
  }

  const event = await verifyWebhookEvent(request, env, env.STRIPE_WEBHOOK_SECRET);
  if (event instanceof Response) return event;

  switch (event.type) {
    case CHECKOUT_COMPLETED:
    case ASYNC_PAYMENT_SUCCEEDED:
    case ASYNC_PAYMENT_FAILED:
      return handleCheckoutEvent(
        env, event.type, event.data.object as Stripe.Checkout.Session, requestLogger(logger, request)
      );
    default:
      return Response.json({ received: true });
  }
}

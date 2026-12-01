// Payment-related constants — merge into your project's src/constants.ts.
// ADAPT: update PACKS prices and session counts to match your pricing.
// ADAPT: update STRIPE_API_VERSION to the latest Stripe API version.

/** Stripe API version — must track the `apiVersion` of the installed `stripe`
 *  package (ApiVersion in node_modules/stripe/cjs/apiVersion.js); a mismatch
 *  is a type error on Stripe.StripeConfig. */
export const STRIPE_API_VERSION = '2026-11-18.endive' as const;

/** Per-request timeout for Stripe API calls (ms); the SDK default is 80 s. */
export const STRIPE_TIMEOUT_MS = 10_000;

/** Automatic SDK retries for transient Stripe failures (connection errors,
 *  409, 5xx, or Stripe-Should-Retry: true). Every retry reuses the request's
 *  Idempotency-Key, so a retried create never produces a second object. */
export const STRIPE_MAX_NETWORK_RETRIES = 2;

/** Window for the server-side fallback idempotency key on POST /api/buy:
 *  repeat buys of the same pack by the same user within one window reuse
 *  one Checkout Session. */
export const IDEMPOTENCY_WINDOW_MS = 5 * 60 * 1000;

/** Valid session pack sizes — must match DB CHECK constraint */
export const VALID_PACK_SIZES = [1, 3, 10] as const;
export type PackSize = (typeof VALID_PACK_SIZES)[number];

/** Maximum times a single coupon code may be redeemed */
export const MAX_COUPON_COUNT = 100;

/** Character length of a coupon code string, e.g. "XXXX-XXXX" = 9 */
export const COUPON_CODE_LENGTH = 9;

/** Unambiguous character set for generated codes (avoids 0/O, 1/I/L confusion) */
export const COUPON_CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

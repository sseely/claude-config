---
paths:
  - "**/*.{ts,tsx,js,mjs,py,go,rs,java,kt,cs,rb,php,jsx,cjs,mts,cts,cpp,cc,cxx,hpp,h,c,ps1,psm1,swift,scala}"
---
# Retry and Idempotency

## Retry policy

- **Max attempts:** 3 (1 original + 2 retries)
- **Backoff:** exponential — 100ms base, 2× multiplier, 5s cap
  - Attempt 1 immediately, attempt 2 ~100ms, attempt 3 ~200ms
- **Jitter:** add ±20% random jitter to prevent thundering herd
- **Timeout:** a timeout bounds one attempt; the retry envelope =
  attempts × timeout + backoff

A worked TypeScript `withRetry` implementing this policy, including the
non-retryable classifier, is in `~/.claude/docs/reference/retry-idempotency.md`.

## When NOT to retry

- **4xx errors** (except 429): the request is broken; retrying won't help
  - 400 Bad Request, 401 Unauthorized, 403 Forbidden, 404 Not Found → fail immediately
  - 409 Conflict → fail immediately; the caller must resolve the conflict
- **429 Too Many Requests:** retry after the `Retry-After` header value (or 1s if absent)
- **Non-idempotent operations without idempotency keys:** creating a resource
  twice has real consequences; only retry if you can guarantee deduplication

## When to retry

- **5xx errors:** server-side failures are often transient; retry up to the limit
- **Network timeouts:** connection refused, DNS failure, read timeout

## Idempotency keys

Operations that create or modify state must be safe to retry:

- Generate a UUID or deterministic hash as the idempotency key
- Pass it in a standard header: `Idempotency-Key: <uuid>`
- Server stores the key + response for 24h; duplicate requests return the cached response
- Key scope: per-operation, per-client; never reuse keys across different operations

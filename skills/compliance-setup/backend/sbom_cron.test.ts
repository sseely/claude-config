// Tests for the SBOM cron retry policy (rules/retry-idempotency.md): 429 is
// transient and waits for Retry-After, 5xx retries until SBOM_MAX_ATTEMPTS,
// other 4xx are terminal, and the attempt count is persisted per request.
// ADAPT: update the import paths below once merged into your project's
// test/ directory — this file assumes it lives at test/scheduled/sbom_cron.test.ts
// next to src/scheduled/sbom_cron.ts.
import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { env } from 'cloudflare:test';
import { truncateAll, createUser, query } from '../helpers/db';
import { createDbClient } from '../../src/db/client';
import {
  SBOM_MAX_ATTEMPTS,
  PresignedUrlUnavailableError,
  SendGridDeliveryError,
  classifySbomFailure,
  parseRetryAfterMs,
  persistSbomTick,
  sendSbomEmail,
} from '../../src/scheduled/sbom_cron';

const NOW = new Date('2026-11-30T12:00:00Z');
const MS_PER_SECOND = 1000;
const RETRY_AFTER_SECONDS = 30;
const RETRY_AFTER_MS = RETRY_AFTER_SECONDS * MS_PER_SECOND;
const DEFAULT_RETRY_AFTER_MS = 1000;
const HTTP = { BAD_REQUEST: 400, UNAUTHORIZED: 401, FORBIDDEN: 403, TOO_MANY: 429, UNAVAILABLE: 503 } as const;

function sendGridError(status: number, retryAfterMs?: number): SendGridDeliveryError {
  return new SendGridDeliveryError(`SendGrid email failed: ${status}`, status, retryAfterMs);
}

describe('parseRetryAfterMs', () => {
  it('reads delta-seconds', () => {
    expect(parseRetryAfterMs(String(RETRY_AFTER_SECONDS), NOW)).toBe(RETRY_AFTER_MS);
  });

  it('reads an HTTP-date relative to now', () => {
    const later = new Date(NOW.getTime() + RETRY_AFTER_MS).toUTCString();
    expect(parseRetryAfterMs(later, NOW)).toBe(RETRY_AFTER_MS);
  });

  it('clamps an HTTP-date in the past to 0', () => {
    const earlier = new Date(NOW.getTime() - RETRY_AFTER_MS).toUTCString();
    expect(parseRetryAfterMs(earlier, NOW)).toBe(0);
  });

  it.each([null, '', 'soon'])('falls back to 1s for %j', (value: string | null) => {
    expect(parseRetryAfterMs(value, NOW)).toBe(DEFAULT_RETRY_AFTER_MS);
  });
});

describe('classifySbomFailure', () => {
  it('retries a 429 after its Retry-After delay', () => {
    expect(classifySbomFailure(sendGridError(HTTP.TOO_MANY, RETRY_AFTER_MS), 0, NOW)).toEqual({
      kind: 'retry',
      attempt: 1,
      status: HTTP.TOO_MANY,
      nextAttemptAt: new Date(NOW.getTime() + RETRY_AFTER_MS),
    });
  });

  it('retries a 5xx on the next tick until the attempt cap, then stops', () => {
    const err = sendGridError(HTTP.UNAVAILABLE);
    const outcomes = [0, 1, 2].map((prior) => classifySbomFailure(err, prior, NOW));

    expect(SBOM_MAX_ATTEMPTS).toBe(3);
    expect(outcomes).toEqual([
      { kind: 'retry', attempt: 1, status: HTTP.UNAVAILABLE, nextAttemptAt: NOW },
      { kind: 'retry', attempt: 2, status: HTTP.UNAVAILABLE, nextAttemptAt: NOW },
      { kind: 'terminal', attempt: 3, status: HTTP.UNAVAILABLE },
    ]);
  });

  it('stops a 429 at the attempt cap too', () => {
    const outcome = classifySbomFailure(sendGridError(HTTP.TOO_MANY, RETRY_AFTER_MS), 2, NOW);
    expect(outcome).toEqual({ kind: 'terminal', attempt: 3, status: HTTP.TOO_MANY });
  });

  it.each([HTTP.BAD_REQUEST, HTTP.UNAUTHORIZED, HTTP.FORBIDDEN])(
    'treats %i as terminal on the first attempt',
    (status: number) => {
      expect(classifySbomFailure(sendGridError(status), 0, NOW)).toEqual({ kind: 'terminal', attempt: 1, status });
    }
  );

  it('treats the presigned-URL placeholder as terminal', () => {
    const outcome = classifySbomFailure(new PresignedUrlUnavailableError('placeholder'), 0, NOW);
    expect(outcome).toEqual({ kind: 'terminal', attempt: 1, status: null });
  });

  it('retries a network error on the next tick', () => {
    const outcome = classifySbomFailure(new TypeError('fetch failed'), 0, NOW);
    expect(outcome).toEqual({ kind: 'retry', attempt: 1, status: null, nextAttemptAt: NOW });
  });
});

describe('sendSbomEmail', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  function stubSendGrid(status: number, headers: Record<string, string> = {}): void {
    vi.stubGlobal('fetch', vi.fn(async () => new Response(null, { status, headers })));
  }

  async function sendError(): Promise<SendGridDeliveryError> {
    const err = await sendSbomEmail(env, 'to@users.test', 'https://spdx', 'https://cdx').catch((e: unknown) => e);
    expect(err).toBeInstanceOf(SendGridDeliveryError);
    return err as SendGridDeliveryError;
  }

  it('carries the Retry-After delay of a 429 on the error', async () => {
    stubSendGrid(HTTP.TOO_MANY, { 'Retry-After': String(RETRY_AFTER_SECONDS) });
    const err = await sendError();
    expect(err.status).toBe(HTTP.TOO_MANY);
    expect(err.retryAfterMs).toBe(RETRY_AFTER_MS);
  });

  it('carries no Retry-After delay on a 5xx', async () => {
    stubSendGrid(HTTP.UNAVAILABLE, { 'Retry-After': String(RETRY_AFTER_SECONDS) });
    const err = await sendError();
    expect(err.status).toBe(HTTP.UNAVAILABLE);
    expect(err.retryAfterMs).toBeUndefined();
  });
});

describe('persistSbomTick', () => {
  beforeEach(async () => {
    await truncateAll();
  });

  async function insertPendingRequest(): Promise<string> {
    const user = await createUser();
    const { rows } = await query<{ id: string }>(
      'INSERT INTO sbom_requests (user_id) VALUES ($1) RETURNING id',
      [user.id]
    );
    return rows[0].id;
  }

  async function loadRequest(id: string) {
    const { rows } = await query<{ status: string; attempt_count: number; next_attempt_at: Date | null }>(
      'SELECT status, attempt_count, next_attempt_at FROM sbom_requests WHERE id = $1',
      [id]
    );
    return rows[0];
  }

  async function persist(tick: Parameters<typeof persistSbomTick>[1]): Promise<void> {
    const db = createDbClient(env);
    try {
      await persistSbomTick(db, tick);
    } finally {
      await db.end();
    }
  }

  it('keeps a retried request pending with its attempt count and next attempt time', async () => {
    const id = await insertPendingRequest();
    const nextAttemptAt = new Date(NOW.getTime() + RETRY_AFTER_MS);

    await persist({ delivered: [], failed: [], retries: [{ id, nextAttemptAt }] });

    expect(await loadRequest(id)).toEqual({ status: 'pending', attempt_count: 1, next_attempt_at: nextAttemptAt });
  });

  it('marks a terminal request failed and counts the attempt', async () => {
    const id = await insertPendingRequest();

    await persist({ delivered: [], failed: [id], retries: [] });

    expect(await loadRequest(id)).toEqual({ status: 'failed', attempt_count: 1, next_attempt_at: null });
  });
});

// SBOM delivery — write to src/scheduled/sbom_cron.ts and call
// processPendingSbomRequests from the `scheduled` export in src/index.ts.
// It processes pending sbom_requests by generating presigned R2 URLs and
// emailing them via SendGrid.
//
// Required vars (wrangler.toml [vars]): R2_ENDPOINT, R2_BUCKET
// Required secrets (`wrangler secret put`; `.dev.vars` locally):
//   R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, SENDGRID_API_KEY
//
// ADAPT markers below — search for "ADAPT" to find the three substitution points.

import { createDbClient, type DbClient } from '../db/client';
import { Env } from '../types';
import { createLogger, idForLog } from '../logger';

const logger = createLogger('compliance');

const SBOM_EXPIRY_HOURS = 48;
const SECONDS_PER_HOUR = 3600;
const MS_PER_SECOND = 1000;
const SBOM_BATCH_LIMIT = 100;
const SENDGRID_TIMEOUT_MS = 5000;

/** Per rules/retry-idempotency.md: 3 attempts in total (1 original + 2 retries). */
export const SBOM_MAX_ATTEMPTS = 3;
/** Retry-After fallback when a 429 carries no usable header (retry-idempotency.md). */
const DEFAULT_RETRY_AFTER_MS = 1000;
const HTTP_TOO_MANY_REQUESTS = 429;
const HTTP_SERVER_ERROR_MIN = 500;

interface PendingSbomRequest {
  id: string;
  user_id: string;
  email: string;
  attempt_count: number;
}

interface DeliveredSbomRequest {
  id: string;
  urls: string;
  expiresAt: Date;
}

interface SbomRetry {
  id: string;
  nextAttemptAt: Date;
}

/** One cron tick's outcomes, persisted together by persistSbomTick. */
export interface SbomTick {
  delivered: DeliveredSbomRequest[];
  failed: string[];
  retries: SbomRetry[];
}

export type SbomFailureOutcome =
  | { kind: 'terminal'; attempt: number; status: number | null }
  | { kind: 'retry'; attempt: number; status: number | null; nextAttemptAt: Date };

/** Thrown by generateR2PresignedUrl until it is replaced with a real
 * implementation. Never retryable — a forged-URL placeholder must never
 * reach production silently, so this is always a terminal delivery failure. */
export class PresignedUrlUnavailableError extends Error {}

/**
 * Thrown by sendSbomEmail. Per rules/retry-idempotency.md: 429 and 5xx are
 * transient (429 waits `retryAfterMs`); any other 4xx is terminal.
 */
export class SendGridDeliveryError extends Error {
  constructor(
    message: string,
    public readonly status: number,
    public readonly retryAfterMs?: number
  ) {
    super(message);
  }
}

export async function processPendingSbomRequests(env: Env): Promise<void> {
  const db = createDbClient(env);
  try {
    const pending = await selectDueRequests(db);
    if (pending.length === 0) return;

    const tick: SbomTick = { delivered: [], failed: [], retries: [] };
    for (const req of pending) {
      try {
        tick.delivered.push(await deliverSbomRequest(env, req));
      } catch (err) {
        recordSbomFailure(req, err, new Date(), tick);
      }
    }

    await persistSbomTick(db, tick);

    logger.info('sbom cron tick complete', {
      total: pending.length,
      delivered: tick.delivered.length,
      failed: tick.failed.length,
      retried: tick.retries.length,
    });
  } finally {
    await db.end();
  }
}

async function selectDueRequests(db: DbClient): Promise<PendingSbomRequest[]> {
  const { rows } = await db.query<PendingSbomRequest>(
    `SELECT sr.id, sr.user_id, u.email, sr.attempt_count
     FROM sbom_requests sr
     JOIN users u ON u.id = sr.user_id
     WHERE sr.status = 'pending'
       AND (sr.next_attempt_at IS NULL OR sr.next_attempt_at <= NOW())
     LIMIT $1`,
    [SBOM_BATCH_LIMIT]
  );
  return rows;
}

/** Generate both SBOM URLs and (optionally) email them. Throws on any
 * failure so the caller can classify retryable vs. terminal errors. */
async function deliverSbomRequest(
  env: Env,
  req: PendingSbomRequest
): Promise<DeliveredSbomRequest> {
  const expiresAt = new Date(Date.now() + SBOM_EXPIRY_HOURS * SECONDS_PER_HOUR * MS_PER_SECOND);
  let spdxUrl = '';
  let cdxUrl = '';

  if (env.R2_ENDPOINT && env.R2_ACCESS_KEY_ID && env.R2_SECRET_ACCESS_KEY) {
    // ADAPT: replace PROJECT_NAME with your SBOM filename prefix
    // ADAPT: replace R2_SBOM_PREFIX with the R2 path prefix (e.g. 'sbom/latest')
    const ttl = SBOM_EXPIRY_HOURS * SECONDS_PER_HOUR;
    spdxUrl = await generateR2PresignedUrl(env, 'R2_SBOM_PREFIX/sbom.PROJECT_NAME.spdx.json', ttl);
    cdxUrl = await generateR2PresignedUrl(env, 'R2_SBOM_PREFIX/sbom.PROJECT_NAME.cdx.json', ttl);
  }

  if (env.SENDGRID_API_KEY && spdxUrl && cdxUrl) {
    await sendSbomEmail(env, req.email, spdxUrl, cdxUrl);
  }

  return { id: req.id, urls: JSON.stringify({ spdx: spdxUrl, cyclonedx: cdxUrl }), expiresAt };
}

function isTransient(err: unknown): boolean {
  if (err instanceof PresignedUrlUnavailableError) return false;
  if (err instanceof SendGridDeliveryError) {
    return err.status === HTTP_TOO_MANY_REQUESTS || err.status >= HTTP_SERVER_ERROR_MIN;
  }
  return true; // network error or timeout
}

/** Pure retry decision for one failed delivery. `priorAttempts` is the
 * persisted attempt_count; the attempt that just failed is priorAttempts + 1. */
export function classifySbomFailure(err: unknown, priorAttempts: number, now: Date): SbomFailureOutcome {
  const attempt = priorAttempts + 1;
  const status = err instanceof SendGridDeliveryError ? err.status : null;
  if (!isTransient(err) || attempt >= SBOM_MAX_ATTEMPTS) return { kind: 'terminal', attempt, status };
  const delayMs = err instanceof SendGridDeliveryError ? (err.retryAfterMs ?? 0) : 0;
  return { kind: 'retry', attempt, status, nextAttemptAt: new Date(now.getTime() + delayMs) };
}

/** Retry-After as delta-seconds or an HTTP-date; 1s when absent or unparseable. */
export function parseRetryAfterMs(value: string | null, now: Date): number {
  const trimmed = value?.trim() ?? '';
  if (/^\d+$/.test(trimmed)) return Number(trimmed) * MS_PER_SECOND;
  const date = Date.parse(trimmed);
  if (Number.isNaN(date)) return DEFAULT_RETRY_AFTER_MS;
  return Math.max(0, date - now.getTime());
}

/** Classify a delivery failure and queue it as terminal (`failed`) or as a
 * retry that stays `pending` until next_attempt_at. */
function recordSbomFailure(req: PendingSbomRequest, err: unknown, now: Date, tick: SbomTick): void {
  const outcome = classifySbomFailure(err, req.attempt_count, now);
  const fields = {
    request_id: idForLog(req.id),
    attempt: outcome.attempt,
    status: outcome.status,
    error: err instanceof Error ? err.message : String(err),
  };

  if (outcome.kind === 'terminal') {
    logger.error('sbom delivery failed permanently', fields);
    tick.failed.push(req.id);
    return;
  }

  // on-call: if SBOM deliveries pile up as `failed` after 3 attempts, check
  // SendGrid status and quota, then reset status = 'pending', attempt_count = 0
  // for the affected rows. Runbook: compliance-setup
  // references/operational-readiness.md.
  logger.warn('sbom delivery failed transiently, retry scheduled', {
    ...fields,
    next_attempt_at: outcome.nextAttemptAt.toISOString(),
  });
  tick.retries.push({ id: req.id, nextAttemptAt: outcome.nextAttemptAt });
}

export async function persistSbomTick(db: DbClient, tick: SbomTick): Promise<void> {
  await markSbomDelivered(db, tick.delivered);
  await markSbomFailed(db, tick.failed);
  await markSbomRetry(db, tick.retries);
}

async function markSbomDelivered(db: DbClient, delivered: DeliveredSbomRequest[]): Promise<void> {
  if (delivered.length === 0) return;
  const ids = delivered.map((d) => d.id);
  const urls = delivered.map((d) => d.urls);
  const expires = delivered.map((d) => d.expiresAt);
  await db.query(
    `UPDATE sbom_requests
     SET status = 'delivered',
         delivered_at = NOW(),
         download_urls = data.urls::jsonb,
         download_expires_at = data.expires_at
     FROM (SELECT unnest($1::uuid[]) AS id,
                  unnest($2::text[])  AS urls,
                  unnest($3::timestamptz[]) AS expires_at) data
     WHERE sbom_requests.id = data.id`,
    [ids, urls, expires]
  );
}

async function markSbomFailed(db: DbClient, failed: string[]): Promise<void> {
  if (failed.length === 0) return;
  await db.query(
    `UPDATE sbom_requests
     SET status = 'failed', attempt_count = attempt_count + 1, next_attempt_at = NULL
     WHERE id = ANY($1::uuid[])`,
    [failed]
  );
}

async function markSbomRetry(db: DbClient, retries: SbomRetry[]): Promise<void> {
  if (retries.length === 0) return;
  await db.query(
    `UPDATE sbom_requests
     SET attempt_count = attempt_count + 1, next_attempt_at = data.next_attempt_at
     FROM (SELECT unnest($1::uuid[]) AS id,
                  unnest($2::timestamptz[]) AS next_attempt_at) data
     WHERE sbom_requests.id = data.id`,
    [retries.map((r) => r.id), retries.map((r) => r.nextAttemptAt)]
  );
}

/**
 * SECURITY WARNING: This is a placeholder that returns unsigned URLs.
 * Production deployments MUST replace this with proper AWS SigV4 signing
 * (e.g. @aws-sdk/s3-request-presigner) or Cloudflare R2's createSignedUrl() API.
 * The current implementation produces URLs that can be forged.
 *
 * See: https://developers.cloudflare.com/r2/api/s3/presigned-urls/
 */
async function generateR2PresignedUrl(
  env: Env,
  key: string,
  expiresInSeconds: number
): Promise<string> {
  // ADAPT: replace with real presigned URL generation before production use —
  // see @aws-sdk/s3-request-presigner example above. This throws so a
  // forged-URL placeholder can never reach production silently.
  throw new PresignedUrlUnavailableError(
    'generateR2PresignedUrl is a placeholder — implement real R2 presigned URLs before enabling SBOM delivery.'
  );
}

export async function sendSbomEmail(
  env: Env,
  toEmail: string,
  spdxUrl: string,
  cdxUrl: string
): Promise<void> {
  // ADAPT: replace NOREPLY_EMAIL and APP_DISPLAY_NAME
  const res = await fetch('https://api.sendgrid.com/v3/mail/send', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${env.SENDGRID_API_KEY}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      personalizations: [{ to: [{ email: toEmail }] }],
      from: { email: 'NOREPLY_EMAIL', name: 'APP_DISPLAY_NAME' },
      subject: 'Your APP_DISPLAY_NAME Software Bill of Materials (SBOM)',
      content: [
        {
          type: 'text/plain',
          value: `Your SBOM download links (valid for ${SBOM_EXPIRY_HOURS} hours):\n\nSPDX 2.3: ${spdxUrl}\nCycloneDX 1.6: ${cdxUrl}\n\nThese links expire in ${SBOM_EXPIRY_HOURS} hours.`,
        },
      ],
    }),
    signal: AbortSignal.timeout(SENDGRID_TIMEOUT_MS),
  });
  if (!res.ok) {
    const retryAfterMs =
      res.status === HTTP_TOO_MANY_REQUESTS ? parseRetryAfterMs(res.headers.get('Retry-After'), new Date()) : undefined;
    throw new SendGridDeliveryError(`SendGrid email failed: ${res.status} ${res.statusText}`, res.status, retryAfterMs);
  }
}

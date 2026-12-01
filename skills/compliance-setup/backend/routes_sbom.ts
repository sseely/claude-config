import { createDbClient, type DbClient } from '../db/client';
import { Env, User } from '../types';
import { logAuditEvent, AuditAction } from '../services/audit';
import { createLogger, requestLogger, idForLog, type Logger } from '../logger';

const logger = createLogger('compliance');

const SBOM_REQUEST_THROTTLE_DAYS = 30;

type RecentSbomRequest = { id: string; requested_at: string };
type CreatedSbomRequest = { id: string; status: string; requested_at: string };

async function findRecentRequest(db: DbClient, userId: string): Promise<RecentSbomRequest | null> {
  const { rows } = await db.query<RecentSbomRequest>(
    `SELECT id, requested_at FROM sbom_requests
     WHERE user_id = $1 AND requested_at > NOW() - INTERVAL '1 day' * $2
     ORDER BY requested_at DESC LIMIT 1`,
    [userId, SBOM_REQUEST_THROTTLE_DAYS]
  );
  return rows[0] ?? null;
}

async function insertRequest(
  db: DbClient,
  userId: string,
  ipAddress: string | undefined
): Promise<CreatedSbomRequest> {
  const { rows } = await db.query<CreatedSbomRequest>(
    `INSERT INTO sbom_requests (user_id, ip_address)
     VALUES ($1, $2::inet)
     RETURNING id, status, requested_at`,
    [userId, ipAddress ?? null]
  );
  return rows[0];
}

function rateLimitedResponse(recent: RecentSbomRequest, userId: string, log: Logger): Response {
  const nextAvailable = new Date(recent.requested_at);
  nextAvailable.setDate(nextAvailable.getDate() + SBOM_REQUEST_THROTTLE_DAYS);
  log.warn('sbom rate limited', { user_id: idForLog(userId) });
  return Response.json(
    { error: 'Rate limited', next_available_at: nextAvailable.toISOString() },
    { status: 429 }
  );
}

// Runs inside db.transaction (one pinned connection; ROLLBACK on throw).
// Locking the user's row first serializes concurrent requests from one user
// (F047): a first request has no sbom_requests row to lock, so the users row
// (FK target of sbom_requests.user_id) is the lock key. The rate-limited path
// writes nothing, so committing it is equivalent to rolling it back.
// on-call: if requests 500 with lock timeouts, check long-running transactions
// on users — this lock is held only for the rate-limit SELECT and the INSERT.
async function createRequestLocked(
  tx: DbClient,
  userId: string,
  ipAddress: string | undefined,
  log: Logger
): Promise<Response | CreatedSbomRequest> {
  await tx.query('SELECT id FROM users WHERE id = $1 FOR UPDATE', [userId]);
  const recent = await findRecentRequest(tx, userId);
  if (recent) return rateLimitedResponse(recent, userId, log);
  return insertRequest(tx, userId, ipAddress);
}

async function createRequestInTransaction(
  db: DbClient,
  userId: string,
  ipAddress: string | undefined,
  log: Logger
): Promise<Response | CreatedSbomRequest> {
  try {
    return await db.transaction((tx) => createRequestLocked(tx, userId, ipAddress, log));
  } catch (err) {
    log.error('sbom request transaction failed', { operation: 'sbom_request', error: String(err) });
    throw err;
  }
}

// POST /api/sbom/request — rate-limited to 1 per user per SBOM_REQUEST_THROTTLE_DAYS
export async function handleRequestSbom(
  request: Request,
  env: Env,
  user: User,
  ctx: ExecutionContext
): Promise<Response> {
  const ipAddress = request.headers.get('CF-Connecting-IP') ?? undefined;
  const db = createDbClient(env);
  try {
    const result = await createRequestInTransaction(
      db, user.id, ipAddress, requestLogger(logger, request)
    );
    if (result instanceof Response) return result;

    ctx.waitUntil(logAuditEvent(env, ctx, {
      actorId: user.id,
      action: AuditAction.SBOM_REQUESTED,
      targetType: 'sbom_request',
      targetId: result.id,
      ipAddress,
    }));
    return Response.json(result, { status: 201 });
  } finally {
    await db.end();
  }
}

// GET /api/sbom/status — returns the most recent request for this user
export async function handleGetSbomStatus(
  request: Request,
  env: Env,
  user: User
): Promise<Response> {
  const db = createDbClient(env);
  try {
    const { rows } = await db.query(
      `SELECT id, status, requested_at, delivered_at, download_urls, download_expires_at
       FROM sbom_requests
       WHERE user_id = $1
       ORDER BY requested_at DESC
       LIMIT 1`,
      [user.id]
    );
    if (rows.length === 0) return Response.json({ status: 'none' });
    return Response.json(rows[0]);
  } finally {
    await db.end();
  }
}

// Scheduled cleanup (Step 3f) — write to src/scheduled/account_cleanup.ts and
// call purgeExpiredAccounts from the `scheduled` export in src/index.ts.
//
// IRREVERSIBLE: this hard-deletes accounts soft-deleted via DELETE /api/me.
// Once executed, user data cannot be recovered (recovery window: 30 days via backup).
// Require explicit user acknowledgement in the UI before calling DELETE /api/me.
// Each deletion is logged with its timestamp and a truncated user ID (idForLog).
//
// ADAPT: if other tables reference users(id) without ON DELETE CASCADE or
// SET NULL, delete or detach those rows first, or the DELETE below fails.

import { createDbClient, type DbClient } from '../db/client';
import { Env } from '../types';
import { createLogger, idForLog } from '../logger';

const logger = createLogger('compliance');

const PURGE_BATCH_LIMIT = 100;

// Constant SQL fragment (no user input); re-checked in the DELETE so an
// account restored after the SELECT is never removed.
const EXPIRED_ACCOUNT = `deleted_at IS NOT NULL
  AND recovery_backup_expires_at < NOW()
  AND has_recovery_backup = true`;

export async function purgeExpiredAccounts(env: Env): Promise<number> {
  const db = createDbClient(env);
  try {
    return await purgeExpiredAccountsWith(db, env.R2_USER_BACKUPS);
  } finally {
    await db.end();
  }
}

/** Purge one batch of expired accounts; returns how many rows were deleted. */
export async function purgeExpiredAccountsWith(
  db: DbClient,
  backups: R2Bucket | undefined
): Promise<number> {
  const { rows } = await db.query<{ id: string }>(
    `SELECT id FROM users WHERE ${EXPIRED_ACCOUNT} LIMIT $1`,
    [PURGE_BATCH_LIMIT]
  );
  let purged = 0;
  for (const { id } of rows) {
    if (await purgeAccount(db, backups, id)) purged += 1;
  }
  logger.info('account purge tick complete', { expired: rows.length, purged });
  return purged;
}

/** Delete the R2 backup first, then the row. If the backup delete fails the
 * row stays, so the next tick retries and no backup outlives its account. */
async function purgeAccount(db: DbClient, backups: R2Bucket | undefined, userId: string): Promise<boolean> {
  try {
    await backups?.delete(`user-backups/${userId}.json`);
    const { rows } = await db.query(
      `DELETE FROM users WHERE id = $1 AND ${EXPIRED_ACCOUNT} RETURNING id`,
      [userId]
    );
    if (rows.length === 0) return false;
    logger.info('expired account purged', { user_id: idForLog(userId) });
    return true;
  } catch (err) {
    // on-call: if this repeats for one user_id, check R2 bucket permissions
    // and FKs on users(id) without ON DELETE CASCADE.
    logger.error('expired account purge failed, retrying next tick', {
      user_id: idForLog(userId),
      error: err instanceof Error ? err.message : String(err),
    });
    return false;
  }
}

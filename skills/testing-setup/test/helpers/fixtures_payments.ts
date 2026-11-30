// Payments fixture builder — copied into the project's test/helpers/ by
// payments-setup (not by testing-setup's foundation phase, because it needs
// the session_packs table that only exists after payments-setup has run).
// ADAPT: update the table/columns if your pack schema differs.

import { query } from './db';

/**
 * Insert a session pack for a user.
 */
export async function createSessionPack(
  userId: string,
  sessionsRemaining = 3
): Promise<{ id: string }> {
  const { rows } = await query<{ id: string }>(
    `INSERT INTO session_packs
       (user_id, pack_size, amount_cents, sessions_remaining)
     VALUES ($1, $2, $3, $4)
     RETURNING id`,
    [userId, 3, 3700, sessionsRemaining]
  );
  return rows[0];
}

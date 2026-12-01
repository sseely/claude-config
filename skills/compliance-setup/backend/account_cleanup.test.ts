// Tests for the scheduled hard-delete of expired soft-deleted accounts (Step 3f).
// ADAPT: update the import paths below once merged into your project's
// test/ directory — this file assumes it lives at
// test/scheduled/account_cleanup.test.ts next to src/scheduled/account_cleanup.ts.
import { describe, it, expect, beforeEach, vi } from 'vitest';
import { env } from 'cloudflare:test';
import { truncateAll, createUser, query } from '../helpers/db';
import { createDbClient } from '../../src/db/client';
import { purgeExpiredAccountsWith } from '../../src/scheduled/account_cleanup';

type Backups = Parameters<typeof purgeExpiredAccountsWith>[1];

function fakeBackups(deleteImpl: (key: string) => Promise<void> = async () => undefined) {
  const remove = vi.fn(deleteImpl);
  return { bucket: { delete: remove } as unknown as Backups, remove };
}

async function softDelete(userId: string, expiresInterval: string): Promise<void> {
  await query(
    `UPDATE users
     SET deleted_at = NOW() - INTERVAL '31 days',
         has_recovery_backup = true,
         recovery_backup_expires_at = NOW() + $2::interval
     WHERE id = $1`,
    [userId, expiresInterval]
  );
}

async function userExists(userId: string): Promise<boolean> {
  const { rows } = await query('SELECT id FROM users WHERE id = $1', [userId]);
  return rows.length === 1;
}

async function purge(backups: Backups): Promise<number> {
  const db = createDbClient(env);
  try {
    return await purgeExpiredAccountsWith(db, backups);
  } finally {
    await db.end();
  }
}

describe('purgeExpiredAccountsWith', () => {
  beforeEach(async () => {
    await truncateAll();
  });

  it('deletes the backup and then the row of an account past its recovery window', async () => {
    const user = await createUser();
    await softDelete(user.id, '-1 day');
    const { bucket, remove } = fakeBackups();

    expect(await purge(bucket)).toBe(1);

    expect(remove).toHaveBeenCalledWith(`user-backups/${user.id}.json`);
    expect(await userExists(user.id)).toBe(false);
  });

  it('keeps an account still inside its recovery window and an active account', async () => {
    const inWindow = await createUser();
    await softDelete(inWindow.id, '1 day');
    const active = await createUser();
    const { bucket, remove } = fakeBackups();

    expect(await purge(bucket)).toBe(0);

    expect(remove).not.toHaveBeenCalled();
    expect(await userExists(inWindow.id)).toBe(true);
    expect(await userExists(active.id)).toBe(true);
  });

  it('keeps the row for the next tick when the backup delete fails', async () => {
    const user = await createUser();
    await softDelete(user.id, '-1 day');
    const { bucket } = fakeBackups(async () => {
      throw new Error('R2 unavailable');
    });

    expect(await purge(bucket)).toBe(0);

    expect(await userExists(user.id)).toBe(true);
  });
});

// Shared test helpers — imported by all test files.
// Core only: nothing here may import auth- or payments-setup output, so this
// file compiles before those skills run. Auth/payments fixtures live in
// fixtures_auth.ts / fixtures_payments.ts (copied by those skills).
// ADAPT: update createUser to match your users table columns.
// ADAPT: add additional fixture builders for your domain entities.
// ADAPT: update DATABASE_URL default to match docker-compose.yml credentials.

import { Pool } from 'pg';

/** Base URL for all test fetch() calls — must match miniflare binding in vitest.config.ts */
export const BASE_URL = 'http://localhost:8787';

// Connects directly to Docker Compose PostgreSQL for test setup/teardown.
const pool = new Pool({
  connectionString:
    process.env.DATABASE_URL ??
    `postgresql://dev:devpass@localhost:${process.env.TEST_PG_PORT ?? '5432'}/myapp`, // ADAPT
});

/**
 * Tables truncateAll() must leave alone.
 * ADAPT: add reference/seed tables whose rows tests rely on.
 */
export const TRUNCATE_EXCLUDE: readonly string[] = ['schema_migrations'];

/**
 * Truncate every table in the public schema (except TRUNCATE_EXCLUDE) in one
 * statement and restart sequences. Tables are discovered from the catalog, so
 * no hand-maintained list exists. Call in beforeEach for a clean slate.
 * Identifiers are quoted; names come from pg_tables, not user input.
 */
export async function truncateAll(): Promise<void> {
  const { rows } = await pool.query<{ tablename: string }>(
    `SELECT tablename FROM pg_tables WHERE schemaname = 'public'`
  );
  const names = rows
    .map((r) => r.tablename)
    .filter((name) => !TRUNCATE_EXCLUDE.includes(name));
  if (names.length === 0) return;
  const list = names.map((name) => `"${name.replace(/"/g, '""')}"`).join(', ');
  await pool.query(`TRUNCATE ${list} RESTART IDENTITY CASCADE`);
}

/** Direct SQL query helper — for assertions and setup not covered by fixtures. */
export async function query<T = Record<string, unknown>>(
  sql: string,
  params?: unknown[]
): Promise<{ rows: T[] }> {
  // pg's QueryResult is not assignable to a bare generic T[] (interfaces
  // without index signatures, e.g. a project's User type, don't satisfy
  // QueryResultRow) — cast internally so callers get a clean T[].
  const result = await pool.query(sql, params);
  return { rows: result.rows as T[] };
}

// ---------------------------------------------------------------------------
// Fixture builders
// ADAPT: add/remove fields to match your users table columns.
// ---------------------------------------------------------------------------

/**
 * Insert a test user. Returns id and email.
 * Each call produces a unique user via a random suffix.
 */
export async function createUser(
  overrides: Partial<{
    linkedin_id: string; // ADAPT: remove if not using LinkedIn auth
    email:       string;
    name:        string;
  }> = {}
): Promise<{ id: string; email: string }> {
  const unique = crypto.randomUUID().slice(0, 8);
  const { rows } = await pool.query(
    `INSERT INTO users (linkedin_id, email, name)  -- ADAPT: update columns
     VALUES ($1, $2, $3)
     RETURNING id, email`,
    [
      overrides.linkedin_id ?? `li-${unique}`,
      // `.test` TLD, not a domain a project might use for admins:
      // payments-setup's admin trigger marks its admin domain as is_admin.
      overrides.email       ?? `test-${unique}@users.test`,
      overrides.name        ?? 'Test User',
    ]
  );
  return rows[0];
}

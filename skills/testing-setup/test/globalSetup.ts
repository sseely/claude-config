// Global test setup — runs once before all test files.
// Starts Docker services if PostgreSQL is not already reachable,
// applies the DB schema, and runs all pending migrations.
// ADAPT: update the docker compose service names to match your docker-compose.yml.
// ADAPT: update the schema file path to match your project layout.
// ADAPT: update the migrations directory path if different.
// ADAPT: remove stripe-mock from the docker compose command if not using Stripe.
// ADAPT: project migrations must be idempotent (every migration shipped by the
//        setup skills uses IF NOT EXISTS) — they are re-applied on every run.

import { spawnSync } from 'child_process';
import { existsSync, readdirSync } from 'fs';
import path from 'path';

function run(cmd: string, args: string[], opts: { cwd?: string } = {}): void {
  const result = spawnSync(cmd, args, { stdio: 'inherit', ...opts });
  if (result.status !== 0) {
    throw new Error(`${cmd} ${args.join(' ')} exited with status ${result.status}`);
  }
}

/** Describe the DB target without credentials (host/db only) for error text. */
function describeTarget(dbUrl: string): string {
  try {
    const u = new URL(dbUrl);
    return `${u.hostname}:${u.port || '5432'}${u.pathname}`;
  } catch {
    return '<unparseable DATABASE_URL>';
  }
}

/**
 * Run psql with ON_ERROR_STOP=1 so a failing statement yields a non-zero exit
 * (plain `psql -f` exits 0 on SQL errors). Throws with command, status, stderr.
 */
function runPsql(dbUrl: string, args: string[]): string {
  const result = spawnSync('psql', ['-v', 'ON_ERROR_STOP=1', dbUrl, ...args], {
    encoding: 'utf8',
  });
  if (result.error || result.status !== 0) {
    throw new Error(
      `psql ${args.join(' ')} (target ${describeTarget(dbUrl)}) exited with status ` +
        `${result.status}: ${result.error?.message ?? ''}${result.stderr ?? ''}`
    );
  }
  return result.stdout;
}

let dockerStartedBySetup = false;

export default function setup() {
  const dbUrl =
    process.env.DATABASE_URL ??
    `postgresql://dev:devpass@localhost:${process.env.TEST_PG_PORT ?? '5432'}/myapp`; // ADAPT
  const root = process.cwd();

  // Only start Docker if the DB isn't already reachable.
  // In CI the database service is provided by the workflow; locally we start it.
  const probe = spawnSync('psql', [dbUrl, '-c', 'SELECT 1'], {
    stdio: 'pipe',
    timeout: 5000,
  });
  if (probe.status !== 0) {
    // ADAPT: remove 'stripe-mock' if not using Stripe
    run('docker', ['compose', 'up', '-d', '--wait', 'postgres', 'stripe-mock'], { cwd: root });
    dockerStartedBySetup = true;
  }

  // Apply base schema if the users table doesn't exist yet (sentinel check).
  // A psql failure throws (runPsql); empty stdout means "no rows", i.e. not applied.
  // ADAPT: update sentinel table name if your schema doesn't have a 'users' table.
  const sentinel = runPsql(dbUrl, [
    '-tAc',
    "SELECT 1 FROM information_schema.tables WHERE table_name='users'",
  ]);
  if (!sentinel.trim()) {
    // ADAPT: update path to your base schema file
    runPsql(dbUrl, ['-f', path.join(root, 'src/db/schema.sql')]);
  }

  // Apply all migrations in filename (NNN_ prefix) order. The directory does
  // not exist until a setup skill writes the first migration, so guard it.
  // ADAPT: update path to your migrations directory
  const migrationsDir = path.join(root, 'src/db/migrations');
  const migrations = existsSync(migrationsDir)
    ? readdirSync(migrationsDir)
        .filter((f) => f.endsWith('.sql'))
        .sort()
    : [];
  for (const migration of migrations) {
    try {
      runPsql(dbUrl, ['-f', path.join(migrationsDir, migration)]);
    } catch (err) {
      throw new Error(`Migration ${migration} failed: ${(err as Error).message}`, { cause: err });
    }
  }
}

export function teardown() {
  if (dockerStartedBySetup) {
    spawnSync('docker', ['compose', 'down'], { cwd: process.cwd(), stdio: 'inherit' });
  }
}

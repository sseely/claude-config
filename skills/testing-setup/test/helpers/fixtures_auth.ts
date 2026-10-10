// Auth fixture builder — copied into the project's test/helpers/ by
// auth-setup (not by testing-setup's foundation phase, because it imports
// auth-setup output and would not compile before auth-setup has run).
// ADAPT: update the storeSession import path if oauth utils live elsewhere.

import { createUser } from './db';
// ADAPT: update import path if oauth utils live elsewhere
import { storeSession } from '../../src/utils/oauth';

/**
 * Create a user AND store a session in KV, returning the session cookie string.
 * Use this to make authenticated requests in tests.
 *
 * @param kvEnv  The env object from the test — contains the KV binding.
 */
export async function createUserWithSession(
  // Typed as unknown, not Env, so this test helper has no compile-time
  // dependency on any specific project's Env shape — callers pass their
  // project's KV binding object; storeSession's own signature validates
  // it at the call site.
  kvEnv: unknown,
  overrides?: Parameters<typeof createUser>[0]
): Promise<{ id: string; email: string; cookie: string }> {
  const user  = await createUser(overrides);
  const token = crypto.randomUUID();
  await storeSession(kvEnv as Parameters<typeof storeSession>[0], token, user.id);
  return { ...user, cookie: `session=${token}` };
}

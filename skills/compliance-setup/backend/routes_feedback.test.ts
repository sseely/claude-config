// Route-level tests for the scaffolded POST /api/feedback route.
// ADAPT: update the import paths below once merged into your project's
// test/ directory — this file assumes it lives at the same depth as
// testing-setup's test/helpers/db.ts (e.g. test/routes/feedback.test.ts).
import { describe, it, expect, beforeEach } from 'vitest';
import { env } from 'cloudflare:test';
import { truncateAll, createUser, query } from '../helpers/db';
import { handleSubmitFeedback } from '../../src/routes/feedback';
import type { User } from '../../src/types';

const FEEDBACK_URL = 'http://localhost/api/feedback';

async function loadUser(id: string): Promise<User> {
  const { rows } = await query<User>('SELECT * FROM users WHERE id = $1', [id]);
  return rows[0];
}

// ADAPT: user_feedback.poll_id references your session/item table (migration
// NNN_user_feedback.sql). Insert a row there with whatever columns it requires.
async function createPoll(): Promise<string> {
  const { rows } = await query<{ id: string }>('INSERT INTO polls DEFAULT VALUES RETURNING id');
  return rows[0].id;
}

function post(body: string): Request {
  return new Request(FEEDBACK_URL, { method: 'POST', body, headers: { 'Content-Type': 'application/json' } });
}

async function feedbackRows(userId: string): Promise<{ rating: number }[]> {
  const { rows } = await query<{ rating: number }>(
    'SELECT rating FROM user_feedback WHERE user_id = $1',
    [userId]
  );
  return rows;
}

describe('POST /api/feedback', () => {
  let user: User;

  beforeEach(async () => {
    await truncateAll();
    const created = await createUser();
    user = await loadUser(created.id);
  });

  it('returns 201 and stores a row for a valid rating', async () => {
    const res = await handleSubmitFeedback(post(JSON.stringify({ rating: 4, comment: 'good' })), env, user);

    expect(res.status).toBe(201);
    expect(await res.json()).toEqual({ submitted: true });
    expect(await feedbackRows(user.id)).toEqual([{ rating: 4 }]);
  });

  it.each([
    ['rating 0', { rating: 0 }],
    ['rating 6', { rating: 6 }],
    ['non-number rating', { rating: 'five' }],
  ])('returns 400 and stores nothing for %s', async (_label: string, payload: Record<string, unknown>) => {
    const res = await handleSubmitFeedback(post(JSON.stringify(payload)), env, user);

    expect(res.status).toBe(400);
    expect(await feedbackRows(user.id)).toEqual([]);
  });

  it('returns 400 for an invalid JSON body', async () => {
    const res = await handleSubmitFeedback(post('{not json'), env, user);

    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'Invalid request body' });
  });

  it('upserts: the same (user, poll_id) twice keeps one row with the second rating', async () => {
    const pollId = await createPoll();

    const first = await handleSubmitFeedback(post(JSON.stringify({ rating: 2, poll_id: pollId })), env, user);
    const second = await handleSubmitFeedback(post(JSON.stringify({ rating: 5, poll_id: pollId })), env, user);

    expect(first.status).toBe(201);
    expect(second.status).toBe(201);
    expect(await feedbackRows(user.id)).toEqual([{ rating: 5 }]);
  });
});

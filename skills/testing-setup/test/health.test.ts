import { describe, it, expect, beforeEach } from 'vitest';
import { exports } from 'cloudflare:workers';
import { truncateAll } from './helpers/db';
import { BASE_URL } from './helpers/db';

describe('GET /health', () => {
  beforeEach(async () => {
    await truncateAll();
  });

  it('returns 200', async () => {
    const res = await exports.default.fetch(`${BASE_URL}/health`);
    expect(res.status).toBe(200);
  });
});

// Route-level tests for the scaffolded coupon routes.
// ADAPT: update the import paths below once merged into your project's
// test/ directory — this file assumes it lives at the same depth as
// testing-setup's test/helpers/db.ts (e.g. test/routes/coupons.test.ts).
// requireAuth is mocked rather than exercised through auth-setup's real
// session/KV mechanism — these tests only depend on its
// Promise<User | null> contract, not on how a session is established.
import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { env } from 'cloudflare:test';
import { truncateAll, createUser, query } from '../helpers/db';
import { idForLog } from '../../src/logger';

const mockRequireAuth = vi.fn();
vi.mock('../../src/middleware/auth', () => ({
  requireAuth: (...args: unknown[]) => mockRequireAuth(...args),
}));

const { handleRedeemCoupon, handleListCoupons, handleIssueCoupons } =
  await import('../../src/routes/coupons');

const CONSOLE_METHODS = ['debug', 'log', 'info', 'warn', 'error'] as const;
type ConsoleSpy = ReturnType<typeof vi.spyOn>;

/** Every line written to the console so far, one string per call. */
function loggedLines(spies: ConsoleSpy[]): string[] {
  return spies.flatMap((spy) => spy.mock.calls.map((args: unknown[]) => args.map(String).join(' ')));
}

/** The parsed JSON log entry with the given msg (the logger emits one JSON line per call). */
function logEntry(spies: ConsoleSpy[], msg: string): Record<string, unknown> | undefined {
  return loggedLines(spies)
    .map((line) => JSON.parse(line) as Record<string, unknown>)
    .find((entry) => entry.msg === msg);
}

function jsonRequest(url: string, body: unknown): Request {
  return new Request(url, {
    method:  'POST',
    headers: { 'Content-Type': 'application/json' },
    body:    JSON.stringify(body),
  });
}

interface CouponFields {
  code: string; pack_size: number; max_uses: number;
  expires_at: string; email: string | null;
}

function defaultCouponFields(): CouponFields {
  return {
    code:       `TEST-${crypto.randomUUID().slice(0, 8).toUpperCase()}`,
    pack_size:  1,
    max_uses:   1,
    email:      null,
    expires_at: new Date(Date.now() + 86_400_000).toISOString(),
  };
}

async function insertCoupon(
  overrides: Partial<CouponFields> = {}
): Promise<{ id: string; code: string }> {
  const fields = { ...defaultCouponFields(), ...overrides };
  const { rows } = await query<{ id: string }>(
    `INSERT INTO coupon_codes (code, pack_size, max_uses, email, expires_at)
     VALUES ($1, $2, $3, $4, $5) RETURNING id`,
    [fields.code, fields.pack_size, fields.max_uses, fields.email, fields.expires_at]
  );
  return { id: rows[0].id, code: fields.code };
}

describe('POST /api/coupons/redeem', () => {
  beforeEach(async () => {
    await truncateAll();
    mockRequireAuth.mockReset();
  });

  it('redeems a valid, unexpired, under-capacity coupon', async () => {
    const user = await createUser();
    mockRequireAuth.mockResolvedValue({ ...user, name: 'Test User', is_admin: false });
    const { code } = await insertCoupon({ pack_size: 3, max_uses: 1 });

    const res = await handleRedeemCoupon(
      jsonRequest('http://localhost/api/coupons/redeem', { code }), env
    );

    expect(res.status).toBe(200);
    const body = (await res.json()) as { redeemed: boolean; pack_size: number };
    expect(body.redeemed).toBe(true);
    expect(body.pack_size).toBe(3);
  });

  it('returns 410 for an expired coupon', async () => {
    const user = await createUser();
    mockRequireAuth.mockResolvedValue({ ...user, name: 'Test User', is_admin: false });
    const { code } = await insertCoupon({
      expires_at: new Date(Date.now() - 86_400_000).toISOString(),
    });

    const res = await handleRedeemCoupon(
      jsonRequest('http://localhost/api/coupons/redeem', { code }), env
    );

    expect(res.status).toBe(410);
  });

  it('returns 409 when the same user redeems the same coupon twice', async () => {
    const user = await createUser();
    mockRequireAuth.mockResolvedValue({ ...user, name: 'Test User', is_admin: false });
    const { code } = await insertCoupon({ max_uses: 5 });

    const first = await handleRedeemCoupon(
      jsonRequest('http://localhost/api/coupons/redeem', { code }), env
    );
    const second = await handleRedeemCoupon(
      jsonRequest('http://localhost/api/coupons/redeem', { code }), env
    );

    expect(first.status).toBe(200);
    expect(second.status).toBe(409);
  });
});

describe('GET /api/admin/coupons', () => {
  beforeEach(async () => {
    await truncateAll();
    mockRequireAuth.mockReset();
  });

  it('returns 403 for an authenticated non-admin user', async () => {
    const user = await createUser();
    mockRequireAuth.mockResolvedValue({ ...user, name: 'Test User', is_admin: false });

    const res = await handleListCoupons(new Request('http://localhost/api/admin/coupons'), env);

    expect(res.status).toBe(403);
  });
});

// A coupon code is a bearer credential: it must never reach a log line in any
// form. Logs identify the coupon row as coupon_id: idForLog(id) instead.
describe('coupon logging', () => {
  let spies: ConsoleSpy[];

  beforeEach(async () => {
    await truncateAll();
    mockRequireAuth.mockReset();
    spies = CONSOLE_METHODS.map((m) => vi.spyOn(console, m).mockImplementation(() => {}));
  });

  afterEach(() => {
    spies.forEach((spy) => spy.mockRestore());
  });

  it('never logs the code on redeem, and logs coupon_id and user_id prefixes', async () => {
    const user = await createUser();
    mockRequireAuth.mockResolvedValue({ ...user, name: 'Test User', is_admin: false });
    const { id, code } = await insertCoupon();

    const res = await handleRedeemCoupon(
      jsonRequest('http://localhost/api/coupons/redeem', { code }), env
    );

    expect(res.status).toBe(200);
    for (const line of loggedLines(spies)) expect(line.toUpperCase()).not.toContain(code);
    expect(logEntry(spies, 'coupon redeemed')).toMatchObject({
      coupon_id: idForLog(id), user_id: idForLog(user.id), pack_size: 1,
    });
  });

  it('never logs the issued code, and logs coupon_id and the issuer user_id prefix', async () => {
    const admin = await createUser();
    mockRequireAuth.mockResolvedValue({ ...admin, name: 'Admin', is_admin: true });

    const res = await handleIssueCoupons(
      jsonRequest('http://localhost/api/coupons/issue', { pack_size: 1, max_uses: 2 }), env
    );

    expect(res.status).toBe(201);
    const { code } = (await res.json()) as { code: string };
    const { rows } = await query<{ id: string }>(
      'SELECT id FROM coupon_codes WHERE code = $1', [code]
    );
    for (const line of loggedLines(spies)) expect(line.toUpperCase()).not.toContain(code);
    const entry = logEntry(spies, 'coupon issued');
    expect(entry).toMatchObject({ coupon_id: idForLog(rows[0].id), user_id: idForLog(admin.id) });
    expect(entry).not.toHaveProperty('code');
  });
});

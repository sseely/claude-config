import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { createLogger, idForLog, requestLogger } from './logger';

const TRACE_ID = '4bf92f3577b34da6a3ce929d0e0e4736';
const TRACEPARENT = `00-${TRACE_ID}-00f067aa0ba902b7-01`;

function parsed(spy: ReturnType<typeof vi.spyOn>): Record<string, unknown> {
  return JSON.parse(spy.mock.calls[0]![0] as string);
}

function req(url: string, headers: Record<string, string> = {}): Request {
  return new Request(url, { headers });
}

beforeEach(() => {
  vi.spyOn(console, 'debug').mockImplementation(() => {});
  vi.spyOn(console, 'log').mockImplementation(() => {});
  vi.spyOn(console, 'warn').mockImplementation(() => {});
  vi.spyOn(console, 'error').mockImplementation(() => {});
});
afterEach(() => vi.restoreAllMocks());

describe('createLogger', () => {
  it('routes levels to console methods and emits required fields', () => {
    const log = createLogger('auth');
    log.debug('d');
    log.info('i');
    log.warn('w');
    log.error('e');
    expect(console.debug).toHaveBeenCalledTimes(1);
    expect(console.log).toHaveBeenCalledTimes(1);
    expect(console.warn).toHaveBeenCalledTimes(1);
    expect(console.error).toHaveBeenCalledTimes(1);
    const line = parsed(vi.spyOn(console, 'error'));
    expect(line).toMatchObject({ level: 'error', msg: 'e', service: 'auth' });
    expect(new Date(line.ts as string).toISOString()).toBe(line.ts);
  });

  it('merges per-call fields', () => {
    createLogger('auth').info('hi', { code: 1 });
    expect(parsed(console.log as never)).toMatchObject({ level: 'info', code: 1 });
  });

  it('does not let fields override reserved keys', () => {
    createLogger('auth').warn('real', { level: 'x', msg: 'x', ts: 'x', service: 'x', keep: 1 });
    const line = parsed(console.warn as never);
    expect(line).toMatchObject({ level: 'warn', msg: 'real', service: 'auth', keep: 1 });
    expect(line.ts).not.toBe('x');
  });

  it('child adds base fields and stacks', () => {
    createLogger('auth').child({ trace_id: 'abc' }).child({ job_id: 'j1' }).error('boom', { code: 1 });
    expect(parsed(console.error as never)).toMatchObject({
      level: 'error', msg: 'boom', service: 'auth', trace_id: 'abc', job_id: 'j1', code: 1,
    });
  });

  it('call fields override child fields', () => {
    createLogger('auth').child({ a: 1 }).info('m', { a: 2 });
    expect(parsed(console.log as never).a).toBe(2);
  });
});

describe('idForLog', () => {
  it('truncates an id to its first 8 characters', () => {
    expect(idForLog('0123456789abcdef')).toBe('01234567');
  });

  it('returns an id of 8 characters or fewer unchanged', () => {
    expect(idForLog('abc')).toBe('abc');
    expect(idForLog('01234567')).toBe('01234567');
    expect(idForLog('')).toBe('');
  });
});

describe('requestLogger', () => {
  const base = () => createLogger('payments');

  it('uses the traceparent trace-id and drops the query string', () => {
    requestLogger(base(), req('https://x.test/a/b?token=secret', { traceparent: TRACEPARENT })).info('m');
    const line = parsed(console.log as never);
    expect(line).toMatchObject({ trace_id: TRACE_ID, method: 'GET', path: '/a/b' });
    expect(JSON.stringify(line)).not.toContain('secret');
  });

  it('falls back to cf-ray when traceparent is invalid', () => {
    requestLogger(base(), req('https://x.test/p', { traceparent: 'garbage', 'cf-ray': 'ray123-LHR' })).info('m');
    expect(parsed(console.log as never).trace_id).toBe('ray123-LHR');
  });

  it('generates a uuid when no header is present', () => {
    requestLogger(base(), req('https://x.test/p')).info('m');
    expect(parsed(console.log as never).trace_id).toMatch(/^[0-9a-f-]{36}$/);
  });
});

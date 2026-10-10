// Tests for captureEvent — run with the project's Vitest + Workers pool
// (see testing-setup/config/vitest.config.ts). ADAPT: update the Env import
// path to match this project's actual types module.
import { describe, expect, it, vi, beforeEach, afterEach } from 'vitest';
import { captureEvent } from './services_analytics';
import { Env } from '../types';
import { POSTHOG_TIMEOUT_MS } from '../shared/constants_analytics';

function makeEnv(overrides: Partial<Env> = {}): Env {
  return {
    POSTHOG_API_KEY: 'phc_test_key',
    POSTHOG_HOST: 'https://posthog.test',
    ...overrides,
  } as Env;
}

/** Parsed JSON line from the first console.warn call (the shared logger's output). */
function warnLine(): Record<string, unknown> {
  return JSON.parse(vi.mocked(console.warn).mock.calls[0]![0] as string);
}

describe('captureEvent', () => {
  let fetchMock: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    fetchMock = vi.fn().mockResolvedValue(new Response(null, { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);
    vi.spyOn(console, 'warn').mockImplementation(() => {});
  });

  afterEach(() => {
    vi.unstubAllGlobals();
    vi.restoreAllMocks();
  });

  it('no-ops and does not call fetch when consent is not granted', () => {
    captureEvent(makeEnv(), 'user-1', 'test_event', false);

    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('no-ops when POSTHOG_API_KEY is unset, even with consent granted', () => {
    captureEvent(makeEnv({ POSTHOG_API_KEY: undefined }), 'user-1', 'test_event', true);

    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('posts to PostHog when consent is granted and a key is configured', async () => {
    captureEvent(makeEnv(), 'user-1', 'test_event', true, { properties: { foo: 'bar' } });
    await vi.waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(1));

    const [url, init] = fetchMock.mock.calls[0] as [string, RequestInit];
    expect(url).toBe('https://posthog.test/i/v0/e/');
    const body = JSON.parse(init.body as string);
    expect(body).toEqual({
      api_key: 'phc_test_key',
      event: 'test_event',
      distinct_id: 'user-1',
      properties: { foo: 'bar' },
    });
  });

  it('warns naming the HTTP status on a non-2xx response', async () => {
    fetchMock.mockResolvedValue(new Response(null, { status: 500 }));

    captureEvent(makeEnv(), 'user-1', 'test_event', true);
    await vi.waitFor(() => expect(console.warn).toHaveBeenCalledTimes(1));
    expect(warnLine()).toMatchObject({
      level: 'warn', service: 'analytics', event: 'test_event', status: 500,
    });
  });

  it('warns with the error message on a network-level rejection', async () => {
    fetchMock.mockRejectedValue(new Error('network down'));

    captureEvent(makeEnv(), 'user-1', 'test_event', true);
    await vi.waitFor(() => expect(console.warn).toHaveBeenCalledTimes(1));
    expect(warnLine()).toMatchObject({
      level: 'warn', service: 'analytics', event: 'test_event', error: 'network down',
    });
  });

  it('aborts a hung fetch after POSTHOG_TIMEOUT_MS and does not throw', async () => {
    // AbortSignal.timeout ignores fake timers, so drive the signal by hand.
    const controller = new AbortController();
    const timeoutSpy = vi.spyOn(AbortSignal, 'timeout').mockReturnValue(controller.signal);
    fetchMock.mockImplementation(
      (_url: string, init: RequestInit) =>
        new Promise((_resolve, reject) => {
          init.signal?.addEventListener('abort', () =>
            reject(new DOMException('timed out', 'TimeoutError'))
          );
        })
    );

    expect(() => captureEvent(makeEnv(), 'user-1', 'test_event', true)).not.toThrow();
    expect(timeoutSpy).toHaveBeenCalledWith(POSTHOG_TIMEOUT_MS);
    const init = fetchMock.mock.calls[0]![1] as RequestInit;
    expect(init.signal).toBe(controller.signal);

    controller.abort();
    await vi.waitFor(() => expect(console.warn).toHaveBeenCalledTimes(1));
  });
});

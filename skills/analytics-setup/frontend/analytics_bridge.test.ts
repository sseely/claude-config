// Pure test for the analytics event bridge — no DOM, no React.
import { describe, expect, it, vi, afterEach } from 'vitest';
import { pathnameOf, registerCapture, trackEvent } from './analytics_bridge';

describe('analytics_bridge', () => {
  afterEach(() => registerCapture(null));

  it('is a no-op before a handler is registered', () => {
    expect(() => trackEvent('api_error', { status: 500 })).not.toThrow();
  });

  it('forwards event and properties once registered', () => {
    const fn = vi.fn();
    registerCapture(fn);
    trackEvent('api_error', { status: 500 });
    expect(fn).toHaveBeenCalledTimes(1);
    expect(fn).toHaveBeenCalledWith('api_error', { status: 500 });
  });

  it('is a no-op again after registerCapture(null)', () => {
    const fn = vi.fn();
    registerCapture(fn);
    registerCapture(null);
    trackEvent('api_error');
    expect(fn).not.toHaveBeenCalled();
  });

  describe('pathnameOf (api_error path is sent without query or fragment)', () => {
    it('drops the query string and fragment from a relative url', () => {
      expect(pathnameOf('/api/items/42?token=secret&page=2#top')).toBe('/api/items/42');
    });

    it('drops the origin and query string from an absolute url', () => {
      expect(pathnameOf('https://api.example.com/v1/polls?email=a%40b.c')).toBe('/v1/polls');
    });

    it('keeps a path that has no query string unchanged', () => {
      expect(pathnameOf('/api/me')).toBe('/api/me');
    });

    it('never yields a string containing "?" or "#"', () => {
      const inputs = ['/a?b=c', '/a#b', '/a?b=c#d', 'https://h/a?b#c', 'a/b?c=d'];
      for (const input of inputs) {
        expect(pathnameOf(input)).not.toMatch(/[?#]/);
      }
    });

    it('sends only the pathname through trackEvent for an api_error', () => {
      const fn = vi.fn();
      registerCapture(fn);
      trackEvent('api_error', { status: 401, path: pathnameOf('/api/me?session=abc'), method: 'GET' });
      expect(fn).toHaveBeenCalledWith('api_error', { status: 401, path: '/api/me', method: 'GET' });
    });
  });

  it('replaces a previously registered handler', () => {
    const first = vi.fn();
    const second = vi.fn();
    registerCapture(first);
    registerCapture(second);
    trackEvent('e', { a: 1 });
    expect(first).not.toHaveBeenCalled();
    expect(second).toHaveBeenCalledWith('e', { a: 1 });
  });
});

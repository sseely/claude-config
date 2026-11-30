// Pure test for the analytics event bridge — no DOM, no React.
import { describe, expect, it, vi, afterEach } from 'vitest';
import { registerCapture, trackEvent } from './analytics_bridge';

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

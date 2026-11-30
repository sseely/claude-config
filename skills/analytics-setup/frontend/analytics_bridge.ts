// Event bridge for code that cannot call React hooks (api client, services).
// Pure module: no React, no imports. AnalyticsProvider registers its capture
// function on mount; until then (and after unmount) trackEvent is a no-op.

type CaptureFn = (event: string, properties?: Record<string, unknown>) => void;

let handler: CaptureFn | null = null;

export function registerCapture(fn: CaptureFn | null): void {
  handler = fn;
}

export function trackEvent(event: string, properties?: Record<string, unknown>): void {
  handler?.(event, properties);
}

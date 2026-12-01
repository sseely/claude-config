// Frontend PostHog analytics context.
// ADAPT: remove the Termly consent gate if compliance-setup has not been run.
//        In that case, call applyConsent(true) directly in the useEffect.
// ADAPT: update the consent-category key below if using a different CMP than
//        Termly, or a different Termly consent category than "analytics".

import { createContext, useContext, useEffect, useRef, type ReactNode } from 'react';
import posthog from 'posthog-js';
import { registerCapture } from './analytics_bridge';
import { syncConsent } from '../../shared/consent_sync';

// Termly embed poll: 50 attempts x 200ms = give up after ~10s.
const TERMLY_POLL_MS = 200;
const TERMLY_POLL_MAX_ATTEMPTS = 50;

const POSTHOG_KEY  = import.meta.env['VITE_POSTHOG_API_KEY'] as string | undefined;
const POSTHOG_HOST = (import.meta.env['VITE_POSTHOG_HOST'] as string | undefined)
  ?? 'https://us.i.posthog.com';

interface AnalyticsContextValue {
  capture:  (event: string, properties?: Record<string, unknown>) => void;
  identify: (userId: string, traits?: Record<string, unknown>) => void;
  reset:    () => void;
}

// Termly's client-side Event API (consent state + 'consent' event), see
// https://support.termly.io/en/articles/9211494-how-to-use-the-termly-consent-api
// — `window.Termly` exists only once the CMP embed
// script (added by compliance-setup) has finished loading, so every
// access below is guarded.
interface TermlyConsentState {
  analytics?: boolean;
  [category: string]: boolean | undefined;
}
interface TermlyGlobal {
  getConsentState?: () => TermlyConsentState;
  on?: (
    event: 'consent' | 'initialized',
    callback: (data: { consentState?: TermlyConsentState }) => void
  ) => void;
}

// Safe no-op default — components can always call these without null-checking
const AnalyticsContext = createContext<AnalyticsContextValue>({
  capture:  () => {},
  identify: () => {},
  reset:    () => {},
});

export function AnalyticsProvider({ children }: { children: ReactNode }) {
  const initialized = useRef(false);
  const granted = useRef(false); // last known analytics consent

  useEffect(() => {
    function init() {
      if (!POSTHOG_KEY || initialized.current) return;
      posthog.init(POSTHOG_KEY, {
        api_host:         POSTHOG_HOST,
        autocapture:      false, // Manual control — fire only the events in AnalyticsEvent
        capture_pageview: false, // Use PageViewTracker component instead
      });
      initialized.current = true;
    }

    // Apply a consent state: init on first grant, opt in/out afterwards so
    // withdrawal stops capture immediately and clears the identity.
    function applyConsent(next: boolean) {
      if (next && !initialized.current) init();
      else if (initialized.current) syncConsent(posthog, next, granted.current);
      granted.current = next && initialized.current;
    }

    // ADAPT: if not using Termly (compliance-setup not run), replace this block with:
    //   applyConsent(true);
    // and remove checkAndSubscribe/the polling fallback below.
    function checkAndSubscribe(): boolean {
      const termly = (window as Window & { Termly?: TermlyGlobal }).Termly;
      if (!termly?.on) return false;
      applyConsent(termly.getConsentState?.().analytics === true);
      termly.on('consent', (data) => {
        applyConsent(data?.consentState?.analytics === true);
      });
      return true;
    }

    if (checkAndSubscribe()) return;

    // compliance-setup's Termly embed script loads asynchronously, so
    // `window.Termly` may not exist yet on mount — poll until it does, at most
    // TERMLY_POLL_MAX_ATTEMPTS times (no consent signal means no analytics).
    let attempts = 0;
    const pollId = window.setInterval(() => {
      attempts += 1;
      if (checkAndSubscribe() || attempts >= TERMLY_POLL_MAX_ATTEMPTS) {
        window.clearInterval(pollId);
      }
    }, TERMLY_POLL_MS);
    return () => window.clearInterval(pollId);
  }, []);

  const value: AnalyticsContextValue = {
    capture(event, properties) {
      if (!initialized.current || !granted.current) return;
      posthog.capture(event, properties);
    },
    identify(userId, traits) {
      if (!initialized.current || !granted.current) return;
      posthog.identify(userId, traits);
    },
    reset() {
      if (!initialized.current) return;
      posthog.reset();
    },
  };

  // Expose capture to plain modules (api client) via the bridge.
  const captureRef = useRef(value.capture);
  captureRef.current = value.capture;
  useEffect(() => {
    registerCapture((event, properties) => captureRef.current(event, properties));
    return () => registerCapture(null);
  }, []);

  return (
    <AnalyticsContext.Provider value={value}>
      {children}
    </AnalyticsContext.Provider>
  );
}

export function useAnalytics(): AnalyticsContextValue {
  return useContext(AnalyticsContext);
}

// Pure consent-transition helper: keeps posthog-js capture state in step with
// the CMP consent state. Withdrawal must stop capture immediately.

export interface ConsentTarget {
  opt_out_capturing(): void;
  opt_in_capturing(): void;
  reset(): void;
}

export function syncConsent(ph: ConsentTarget, granted: boolean, wasGranted: boolean): void {
  if (granted === wasGranted) return;
  if (granted) {
    ph.opt_in_capturing();
    return;
  }
  ph.opt_out_capturing();
  ph.reset();
}

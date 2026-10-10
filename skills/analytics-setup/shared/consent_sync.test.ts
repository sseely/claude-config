import { describe, expect, it } from 'vitest';
import { syncConsent } from './consent_sync';

function fakePh() {
  const calls: string[] = [];
  return {
    calls,
    opt_out_capturing: () => void calls.push('opt_out_capturing'),
    opt_in_capturing: () => void calls.push('opt_in_capturing'),
    reset: () => void calls.push('reset'),
  };
}

describe('syncConsent', () => {
  it('opts out before reset on withdrawal', () => {
    const ph = fakePh();
    syncConsent(ph, false, true);
    expect(ph.calls).toEqual(['opt_out_capturing', 'reset']);
  });

  it('opts back in on grant after withdrawal', () => {
    const ph = fakePh();
    syncConsent(ph, true, false);
    expect(ph.calls).toEqual(['opt_in_capturing']);
  });

  it('makes no calls when state is unchanged', () => {
    const granted = fakePh();
    syncConsent(granted, true, true);
    const denied = fakePh();
    syncConsent(denied, false, false);
    expect(granted.calls).toEqual([]);
    expect(denied.calls).toEqual([]);
  });
});

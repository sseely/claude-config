// @vitest-environment jsdom
//
// ThemeContext storage-failure test. Copy to src/contexts/ThemeContext.test.tsx.
// Simulates private browsing / disabled storage: every localStorage call throws.
//
// ADAPT: the vi.mock path must match where AuthContext lives (and drop the mock
// entirely if auth-setup was NOT run and ThemeContext no longer imports it).

import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { act, cleanup, render, screen } from '@testing-library/react';
import { ThemeProvider, useTheme } from './ThemeContext';
import { safeGet, safeSet } from './safeStorage';

vi.mock('./AuthContext', () => ({
  useAuth: () => ({ user: { id: 'u1' }, loading: false }),
}));

const STORAGE_ERROR = 'storage disabled';
const KEY = 'colorMode';

function stubMatchMedia(matches: boolean) {
  vi.stubGlobal('matchMedia', (query: string) => ({
    matches,
    media: query,
    addEventListener: () => undefined,
    removeEventListener: () => undefined,
  }));
}

function stubThrowingStorage() {
  const fail = () => {
    throw new Error(STORAGE_ERROR);
  };
  vi.stubGlobal('localStorage', { getItem: fail, setItem: fail, removeItem: fail });
}

function Probe() {
  const { colorMode, contrastMode, themeMode, setThemeMode, setCustomColorMode } = useTheme();
  return (
    <div>
      <span data-testid="color">{colorMode}</span>
      <span data-testid="contrast">{contrastMode}</span>
      <span data-testid="mode">{themeMode}</span>
      <button onClick={() => setThemeMode('custom')}>custom</button>
      <button onClick={() => setCustomColorMode('dark')}>dark</button>
    </div>
  );
}

beforeEach(() => {
  stubMatchMedia(false);
  stubThrowingStorage();
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  delete document.documentElement.dataset.colorMode;
  delete document.documentElement.dataset.contrast;
});

describe('safeStorage', () => {
  it('safeGet returns null when localStorage throws', () => {
    expect(safeGet(KEY)).toBeNull();
  });

  it('safeSet swallows a throwing localStorage', () => {
    expect(() => safeSet(KEY, 'dark')).not.toThrow();
  });

  it('round-trips through a working localStorage', () => {
    const store = new Map<string, string>();
    vi.stubGlobal('localStorage', {
      getItem: (k: string) => store.get(k) ?? null,
      setItem: (k: string, v: string) => void store.set(k, v),
    });
    safeSet(KEY, 'light');
    expect(safeGet(KEY)).toBe('light');
  });
});

describe('ThemeProvider with throwing localStorage', () => {
  it('renders with the default theme', () => {
    render(
      <ThemeProvider>
        <Probe />
      </ThemeProvider>,
    );
    expect(screen.getByTestId('mode').textContent).toBe('system');
    expect(screen.getByTestId('color').textContent).toBe('light');
    expect(screen.getByTestId('contrast').textContent).toBe('standard');
    expect(document.documentElement.dataset.colorMode).toBe('light');
    expect(document.documentElement.dataset.contrast).toBe('standard');
  });

  it('follows the OS dark preference when storage is unreadable', () => {
    stubMatchMedia(true);
    render(
      <ThemeProvider>
        <Probe />
      </ThemeProvider>,
    );
    expect(screen.getByTestId('color').textContent).toBe('dark');
  });

  it('still applies a custom colour mode when storage writes throw', () => {
    render(
      <ThemeProvider>
        <Probe />
      </ThemeProvider>,
    );
    act(() => screen.getByText('custom').click());
    act(() => screen.getByText('dark').click());
    expect(screen.getByTestId('mode').textContent).toBe('custom');
    expect(screen.getByTestId('color').textContent).toBe('dark');
    expect(document.documentElement.dataset.colorMode).toBe('dark');
  });
});

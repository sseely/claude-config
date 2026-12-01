// safeStorage — localStorage access that never throws.
//
// localStorage throws in private browsing, with storage disabled, or when the
// quota is exceeded. Theme and sidebar state are preferences, not data, so a
// failed read falls back to the default and a failed write is dropped.
// Copy next to ThemeContext.tsx (src/contexts/safeStorage.ts).

export function safeGet(key: string): string | null {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
}

export function safeSet(key: string, value: string): void {
  try {
    localStorage.setItem(key, value);
  } catch {
    // Preference only: losing the write is acceptable, crashing the provider is not.
  }
}

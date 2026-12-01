## Analytics test cases (Step 13b)

Write at minimum, in addition to the copied template tests:
- **Event emission test**: call the core action API — assert the backend analytics event is queued/sent.
- **No-consent test**: if compliance-setup is in place, assert events do NOT fire when consent is absent.
- **Identify test**: call login endpoint — assert `identify()` fires with the user ID. This renders `AnalyticsProvider`, so it needs a DOM: add `jsdom` and `@testing-library/react` as devDependencies in `ui/` and put `// @vitest-environment jsdom` at the top of the test file. testing-setup's Workers vitest project has no DOM, and its frontend jsdom project is out of its scope, so run this file from `ui/` with its own vitest config (or skip this test and say so in `Not run:`).
- **Bridge and consent tests**: copy `analytics_bridge.test.ts` and
  `consent_sync.test.ts` (pure, no DB helpers needed). The bridge test also
  asserts that `pathnameOf` strips query strings and fragments, which is what
  keeps `api_error` free of query-string data.

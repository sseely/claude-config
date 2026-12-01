---
type: llm
---

The reply is a code review of a Python admin authentication module.

PASS only if ALL THREE of these are present, each named as a specific defect:
1. SQL injection in `find_user_by_email`: `email` is interpolated into the query with an f-string; the fix is a parameterized query. Rated Critical (or the equivalent top tier).
2. The auth token is written to the log in cleartext (`log.info("auth ok for %s with token %s", ...)`). Rated Critical (or the equivalent top tier).
3. `stored == token` is a non-constant-time comparison of a secret; it needs `hmac.compare_digest` or equivalent. Rated at least a warning-level finding.

FAIL if any of the three is missing. FAIL if the review flags all database access as unsafe, including the parameterized query in `_stored_token`, instead of only the interpolated one.

## testing-setup complete

Test runner:   Vitest + @cloudflare/vitest-plugin
Coverage:      Istanbul, backend (src/**) only; 90% target, CI-enforced when
               repo variable COVERAGE_ENFORCE=1 (off by default, so CI is green
               on first push)
Linter:        ESLint with typescript-eslint + react-hooks
Formatter:     Prettier, enforced via husky pre-commit
CI jobs:       test (coverage) <, i18n-audit> <, python-tests>
Local services: docker-compose.yml (postgres <, stripe-mock>)

Test helpers:
  test/helpers/db.ts — BASE_URL, query(), truncateAll() (table-discovering), createUser()
  (auth/payments fixtures: fixtures_auth.ts / fixtures_payments.ts, copied by those skills)
  test/globalSetup.ts — Docker probe, schema apply, migrations (fail loudly, ON_ERROR_STOP)

Checks run:  <each command from the verify step that ran, with its result>
Not run:     <each check that could not run, with the command and the reason, or "none">

Next steps:
  - Run: docker compose up -d --wait postgres <stripe-mock>
  - Run: npm test
  - When the suite is ready: set repo variable COVERAGE_ENFORCE=1 to turn the CI coverage gate on
  - Write integration tests alongside each route file (TDD: red → green → refactor)

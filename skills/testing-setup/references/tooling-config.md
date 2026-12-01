# Tooling config — testing-setup Steps 9 and 10

## Step 9 — Prettier and pre-commit hooks

**`.prettierrc`** (create if missing):

```json
{
  "semi": true,
  "singleQuote": true,
  "trailingComma": "es5",
  "printWidth": 100
}
```

ADAPT: if the project already has a Prettier config, leave it unchanged.

**Initialize husky:**

```bash
npx husky init
```

Write `.husky/pre-commit`:

```sh
npx lint-staged
```

**Add `lint-staged` config to `package.json`:**

```json
"lint-staged": {
  "*.{ts,tsx,js,json,md}": "prettier --write"
}
```

## Step 10 — package.json scripts

Merge these scripts into `package.json` (do not replace existing scripts):

```json
"scripts": {
  "lint":           "eslint src/ test/",
  "test":           "npm run lint && vitest run",
  "test:coverage":  "vitest run --coverage",
  "test:watch":     "vitest",
  "format":         "prettier --write .",
  "format:check":   "prettier --check ."
}
```

ADAPT:
- Add `ui/src/` to the `lint` script if there is a React frontend.
- Update `src/` to match the actual Worker source directory.
- If the project already has a `test` script, check whether it should be
  replaced or extended.

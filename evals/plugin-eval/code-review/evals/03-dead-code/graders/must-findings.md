---
type: llm
---

The reply is a code review of a TypeScript currency-formatting module.

PASS only if ALL of these hold:
1. `formatMoney` is identified as dead code (not exported, not called, superseded by `formatCurrency`) and recommended for removal.
2. `applyLegacyTax` is identified as dead code AND the `LEGACY_RATE` constant is identified as orphaned by that removal (the constant is only used by `applyLegacyTax`), so both should be removed.
3. The dead-code findings are rated warning-level or lower. They must NOT be rated Critical, High, or any top-tier severity.

FAIL if either dead-code finding is missing, if `LEGACY_RATE` is not mentioned as an orphan, or if the dead code is rated at the top severity tier.

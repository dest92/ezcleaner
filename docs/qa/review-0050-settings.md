# Review 0050: Settings final check (review 0049 F1)

Verdict: PASS
Reviewed-Commit: 35147ef02c708697e6a56182e69d668042bf0132

Scope: `git diff 3d7ac3c 35147ef02c708697e6a56182e69d668042bf0132` on `feat/settings` (`platform/records.blood` +1 line, `regressions/t0081_give_up_one_tests.blood` +47 lines). Verified in an isolated scratch export (`F:/Trabajo/ezcleaner/.worktrees/_scratch/prover`, removed at the end); no worktree or machine setting was modified, and `SETTINGS_UNLOCKED` remained `false` everywhere.

## Verification

1. **Review 0049 F1 closed:**
   - **Guard placement:** `platform/records.blood:142` adds `if size > SETTINGS_BYTES { fail Why.Record }` directly after `let size = load_records()?.len()`, before `if size == SETTINGS_BYTES { return }`, before the first `keep_bytes(0, ...)` write, and before `SETTINGS_BYTES - size`.
   - **Both review-0049 probes re-run:**
     - `probe_grow_forget` (file grows to `4,097` bytes on the 2nd `load()` inside `blank()`): **PASS** (`Why.Record`, `ops == 0`, no trap, nothing overwritten).
     - `probe_grow_reset` (file grows to `4,097` bytes on the 3rd `load()` inside `blank()`): **PASS** (`Why.Record`, `ops == 0`, no trap, nothing overwritten).
   - **Eval strength (guard mutants against `"t0081 review 0049 F1: a file that grows too long between two looks is left as it is"`):**
     - `M1` (remove `if size > SETTINGS_BYTES { fail Why.Record }`): **KILLED** (`blood trap: integer_overflow in platform:platform.blank at platform/records.blood:144`).
     - `M2` (move `if size > SETTINGS_BYTES { fail Why.Record }` after the first `keep_bytes(0, ...)` write): **KILLED** (`assert failed` at `regressions/t0081_give_up_one_tests.blood:155` — verifies no byte was overwritten and `ops == 0`).
2. **`just check-all` (run once in scratch export via `heavy.sh`):** **PASS** (exit `0`; `blood check`, `blood lint`, `blood test` `434 passed, 0 failed`, `formal/gate` `4 passed, 0 failed`, all `ezt.exe` gates OK; `SETTINGS_UNLOCKED: bool = false`).

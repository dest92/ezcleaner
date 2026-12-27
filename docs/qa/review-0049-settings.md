# Review 0049: Settings closing check of review 0048 and merge with main

Verdict: FAIL
Reviewed-Commit: 3d7ac3cefdfcc4308a32a313f2ac875f58009f58

Scope: fix commit `b4a0d4b` (`git diff 5befaac b4a0d4b`) and merge with `main` at `3d7ac3cefdfcc4308a32a313f2ac875f58009f58` on `feat/settings`. Audited and tested in an isolated scratch export (`F:/Trabajo/ezcleaner/.worktrees/_scratch/prover`, removed at the end); no worktree or machine setting was modified, and `SETTINGS_UNLOCKED` remained `false` everywhere.

## Findings

### F1 (FAIL): `blank()` overwrites and traps with `integer_overflow` if a file longer than 4,096 bytes reaches it

- **Where:** `platform/records.blood:139-145` (`blank`), reached from `forget_setting` (`platform/settings.blood:248-252` -> `empty_slots`) and `SettingsReset.Live.reset` (`platform/settings.blood:275-283`).
- **Root cause:**
  ```blood
  priv fn blank() needs { Store } fails { Why } {
      let size = load_records()?.len()
      if size == SETTINGS_BYTES { return }
      keep_bytes(0, Vec.filled<u8>(size, 0).view_of())?
      keep_bytes(size, Vec.filled<u8>(SETTINGS_BYTES - size, 0).view_of())?
  }
  ```
  `fill_up()` previously checked `if size < SETTINGS_BYTES`. Replacing `<` with `if size == SETTINGS_BYTES { return }` leaves `size > SETTINGS_BYTES` unguarded before both `keep_bytes(0, ...)` and `SETTINGS_BYTES - size`.
- **Paths checked:**
  1. **Already `> 4,096` bytes before `forget_setting` or `SettingsReset`:** `find(t)` and `refused_whole()` both reject with `Why.Record` before `blank()` is called.
  2. **File grows past `4,096` bytes between the check (`find(t)` / `refused_whole()`) and `blank()`:** Both `forget_setting` and `SettingsReset.Live.reset` call `Store.load()` twice — first in `find(t)` / `refused_whole()`, then again in `blank()`.
     - On `Store.Settings` (Windows), `ez_journal_at` opens `settings` with `share = 0` (preventing external writers) and `put_file` caps writes at `limit = 4,096`, so `keep_bytes(0, zeros(4,097))` fails `Lost` -> `Why.Record` before writing or reaching line 144 (verified with `poc_grow_reset_capped`, `limit: 4_096`: passed with `Why.Record` and unchanged file).
     - On `Store` itself (including `Store.Memory`, which has no 4,096-byte write cap), when `size = 4,097` reaches `blank()`:
       1. `size == SETTINGS_BYTES` is `false`.
       2. Line 143 (`keep_bytes(0, Vec.filled<u8>(4_097, 0))`) **overwrites and flushes all 4,097 bytes with zeros**.
       3. Line 144 (`SETTINGS_BYTES - size`, `4_096u64 - 4_097u64`) **traps with `blood trap: integer_overflow in platform:platform.blank at platform/records.blood:144`**.
     - Live-verified on both `forget_setting` (`poc_grow_forget`) and `SettingsReset.Live.reset` (`poc_grow_reset_uncapped`), and also triggered by mutant `M5`.
- **Fix:** Add `if size > SETTINGS_BYTES { fail Why.Record }` at the start of `blank()` (before `if size == SETTINGS_BYTES { return }`). That prevents both overwriting and unsigned underflow on every `Store` implementation. Add a regression eval covering a `Store` whose file grows past `4,096` bytes between the first and second `load()` for both `forget_setting` and `SettingsReset.reset`, asserting `Why.Record` and `ops == 0`.

## Checklist Verification

1. **Review 0048 F1 (both paths, all settings, sectors in any order, and full-size files):** **PASS**
   - Short files (`1 <= size < 4,096`): `blank()` zeros `0..size` and flushes while `len < 4,096`, then grows `size..4,096` with zeros and flushes, and only then `empty_slots(t)` writes `fresh(t)`. Under any sector reordering in any of the three writes, all other settings remain `Damaged` (verified by `t0081` across all 4 `was_on` × all 4 `t` × sizes × all 6 steps × all 512 sector subsets, plus path 2 reset cuts followed by `forget_setting`).
   - Full-size files (`size == 4,096`): `blank()` returns immediately on `size == SETTINGS_BYTES`; `empty_slots(t)` writes only `t`'s two slots and preserves every other setting's sound record (`t0079:82-101`, `M1` KILLED).
2. **`blank()` with files longer than 4,096 bytes:** **FAIL (F1)** — see above.
3. **Review 0048 N1 to N4:** **PASS (all 4 closed)**
   - **N1:** `if !Registry.unlocked() { fail Why.Locked }` added in `SettingsReset.Live.reset` (`platform/settings.blood:279`) and tested in `t0080:227-231` (`M6` KILLED).
   - **N2:** `std.mem.take(mut d.reset)` performs check-and-clear atomically in one `with_mutex` (`platform/settings.blood:277`, `M7` KILLED).
   - **N3:** `regressions.settings.reset` now uses the caller's `std.sys.Random` directly; `blood lint` emits zero advice on it.
   - **N4:** `docs/settings.md:36` clearly distinguishes short files (judged as a whole, blanked before `forget_setting`) from full-size files (judged setting by setting).
4. **Merge with `main` (`3d7ac3cefdfcc4308a32a313f2ac875f58009f58` vs `main`):** **PASS**
   - `app/` and `crash/`: 0 diffs from `main`.
   - `core/`: adds only `core/tweak.blood`.
   - `platform/`: differs only in settings files and reviewed settings hooks (`gate_tests`, `journal`, `journal_tests`, `native/journal.c`, `package`, `pages`, `store`, `store_gap_tests`, `store_tests`, `win`).
   - `tools/`: adds only exact settings rows in `tools/allowlist.blood` and the gateway test in `tools/gateway_tests.blood`.
   - No eval got weaker (`t0067` updated `6 -> 8` private extern services for `User32` and `SettingsApi`; `t0079` extended short-file steps `0..4 -> 0..6` for the third write; `t0081` added).
5. **Gates and Mutants:**
   - `just check-all` (run once in scratch export via `heavy.sh`): **PASS** (exit 0; `blood check`, `blood lint`, `blood test` `433 passed, 0 failed`, `formal/gate` `4 passed, 0 failed`, all `ezt.exe` gates OK; `SETTINGS_UNLOCKED = false`).
   - 8 mutants in the changed lines of `b4a0d4b` (none touching `SETTINGS_UNLOCKED`): **8/8 KILLED**.

## Mutant Table (8/8 KILLED)

| ID | File | Mutation | Result | Caught By |
| --- | --- | --- | --- | --- |
| M1 | `platform/records.blood` | `blank`: `size > SETTINGS_BYTES` instead of `size == SETTINGS_BYTES` (zeros full-size file) | KILLED | `t0079` (giving up one leaves another on) |
| M2 | `platform/records.blood` | `blank`: skip zeroing `0..size` before extending (F1 regression) | KILLED | `t0079`, `t0080` |
| M3 | `platform/records.blood` | `blank`: extend `size..4096` before zeroing `0..size` | KILLED | `t0080` (sector-cut reset) |
| M4 | `platform/records.blood` | `blank`: zero `0..size` without extending to 4,096 | KILLED | `t0079` (short-file cut, `told_and_given_up`) |
| M5 | `platform/records.blood` | `refused_whole`: relax `data.len() > SETTINGS_BYTES` check | KILLED | `t0080` (trapped `integer_overflow` in `blank:144`) |
| M6 | `platform/settings.blood` | `SettingsReset.Live.reset`: drop `if !Registry.unlocked()` (N1) | KILLED | `t0080` (question asked first, line 230) |
| M7 | `platform/settings.blood` | `SettingsReset.Live.reset`: read `d.reset` without `std.mem.take` (N2) | KILLED | `t0080` (question asked first, line 204) |
| M8 | `platform/settings.blood` | `SettingsReset.Live.reset`: drop `refused_whole()?` re-check | KILLED | `t0080` (question asked first, line 236) |

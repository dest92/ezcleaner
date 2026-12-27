# Review 0048: Settings closing check on the final engine

Verdict: FAIL
Reviewed-Commit: 5befaac5ce4b8c047fd8303b34ef585602673b03

Scope: `git diff 1d40906 5befaac5ce4b8c047fd8303b34ef585602673b03` on `feat/settings` (`39d624b` and `5befaac`), excluding changes inherited from approved `feat/engine` (`8720daf`). Audited and tested in an isolated scratch export (`F:/Trabajo/ezcleaner/.worktrees/_scratch/prover`, removed at the end); no worktree or machine setting was modified, and `SETTINGS_UNLOCKED` remained `false` everywhere.

## Findings

### F1 (FAIL): `empty_slots` silently clears `Damaged` on OTHER settings in a short file, reviving old `unused` records without confirmation

- **Where:** `platform/records.blood:135-138, 156-160` (`fill_up`, `empty_slots`), `docs/settings.md:35-36`, `regressions/t0079_silent_settings_tests.blood:29-76`, `regressions/t0080_settings_reset_tests.blood:71-88, 102-136`.
- **Root cause:**
  ```blood
  /// Only what the user gave up is emptied. In a file that was short the others stay damaged.
  priv fn empty_slots(t: core.Tweak) needs { Store } fails { Why } {
      fill_up()?
      keep_bytes(tweak_code(t) * 2 * SLOT, fresh(t).view_of())?
  }
  ```
  `find(t)` (`platform/records.blood:111-115`) returns `.Damaged` for every setting on any short file (`0 < len < 4,096`) where `unreserved(data, fresh_file())` is `true` — which includes not only all-zero files, but also any prefix of `fresh_file()` (or mix of `fresh_file()` bytes and zeros) of length `1,024..4,095`. On such a file, `refused_size()` fails `Why.Already`, so `SettingsReset` is unavailable and per-setting `forget_setting` is the only way forward.
  However, `empty_slots(t)` calls `fill_up()` (appending zeros at `size..4096`) **without zeroing `0..size` first**. Once the file reaches `4,096` bytes, `find(other)` switches to the full-size path and decodes every setting whose two `unused` slots were already present in `0..size` (`0..1024` for `.Extensions`, `1024..2048` for `.Hidden`, `2048..3072` for `.Dark`) as `.Nothing` (`.Off` / `.Already`), silently erasing `.Damaged` for settings the user never confirmed!
- **Two live-verified failure paths:**
  1. **Short cut-first-write with an earlier setting `On` (`poc1a`):** `.Extensions` was `On` before (earlier value lost); disk holds `fresh_file()[0..2048]` (`2,048` bytes). Before `forget_setting(.Mouse)`, all 4 settings report `Status.Damaged` and `undo(.Extensions, .None)` fails `Why.Damaged`. User confirms `forget_setting(.Mouse)` only. Immediately after `forget_setting(.Mouse)`, `tweak_status(.Extensions)` silently flips from `Damaged` to `Already` ("on without us"), `undo(.Extensions, .None)` flips from `Why.Damaged` to `Why.Already`, and `tweak_status(.Hidden)` flips from `Damaged` to `Off` — even if `empty_slots(.Mouse)` fails after `fill_up()` before writing `fresh(.Mouse)`. (Live PoC failed at `assert state(q, .Extensions) == .Damaged`.)
  2. **Out-of-order cut during `SettingsReset` followed by `forget_setting` (`poc1b`):** `.Hidden` was `On` (slots 2–3) and `.Extensions` untouched (`fresh(.Extensions)` in slots 0–1), truncated to `2,048` bytes (refused as a whole). `SettingsReset` runs Step 1 (`keep_bytes(0, zeros(2048))`), cut at flush with sectors 2–3 written to zeros and sectors 0–1 not written (`set = 24`). The resulting `2,048`-byte file is `fresh(.Extensions)` + `zeros(1024)`: all 4 settings report `Damaged` and `SettingsReset` refuses with `Why.Already`, forcing the user to call `forget_setting(.Hidden)`. `empty_slots(.Hidden)` then extends the file to `4,096` without zeroing `0..2048`, reviving the old `fresh(.Extensions)` records so `.Extensions` silently flips from `Damaged` to `Off` (or `Already`) without `forget_setting(.Extensions)`. (Live PoC failed at `assert state(cut, .Extensions) == .Damaged`.)
- **Why this fails:**
  - An earlier value reported as `Damaged` is forgotten without confirmation and without being told when the user calls `forget_setting` on a different setting (and after an out-of-order `SettingsReset` cut, old `unused` records count again).
  - False claim in `docs/settings.md:35` ("`forget_setting`, which empties its two slots and leaves Windows and the other settings as they are") and `platform/records.blood:156` ("In a file that was short the others stay damaged.").
  - Both `t0079` and `t0080` missed this because `t0079` only tested `700` zero bytes for short-file `forget_setting` and only checked `t = .Mouse` (the last slot) without asserting `state(q, other) == .Damaged` on cut first writes, while `t0080` only constructed the single-setting-on sector-cut case with `.Extensions` (slot 0) `On` and did not call `forget_setting` after a cut landed in `Damaged`.
- **Fix:** When `size < SETTINGS_BYTES` in `empty_slots(t)`, zero `0..size` and flush first (while the file is still `< 4,096` bytes, so any cut leaves it short and `unreserved` = all 4 `Damaged`), then `fill_up()` to `4,096` and flush (all zeros = all 4 `Damaged`), then write `fresh(t)`. Add regression evals in `t0079` (short cut first writes `1,024..4,095` with `.Extensions` `On`, checking all other settings stay `Damaged` across every sector-reordered cut of `forget_setting`) and `t0080` (`.Hidden` `On` with untouched `.Extensions`, out-of-order reset cut landing in `Damaged`, followed by `forget_setting(.Hidden)` asserting `.Extensions` stays `Damaged`).

## Notes

### N1: `SettingsReset.Live.reset(r)` does not re-check `Registry.unlocked()`
- **Where:** `platform/settings.blood:273-279`.
- `SettingsReset.Live.damaged()` checks `if !Registry.unlocked() { fail Why.Locked }` and `not_high()?` before reading the store or drawing a ticket, and `reset(r)` re-checks `not_high()?` after consuming the ticket, but `reset(r)` omits `if !Registry.unlocked() { fail Why.Locked }`.
- On `Registry.Win`, `unlocked()` returns compile-time `const SETTINGS_UNLOCKED = false`, so `damaged()` never issues a ticket while locked and `reset(r)` fails `Why.Ticket` without touching the file (not a bypass of `SETTINGS_UNLOCKED` on Windows). Against a dynamic `Registry` layer (`Registry.Desk`), flipping `unlocked` to `false` between `damaged()` and `reset(r)` allows `reset(r)` to succeed and overwrite the file (`poc2` failed at `assert refusal(r) == .Some(.Locked)`). Adding `if !Registry.unlocked() { fail Why.Locked }` right before `not_high()?` in `reset(r)` makes `reset` consistent with `damaged` and `may_change`.

### N2: Two separate mutex acquisitions in `SettingsReset.Live.reset(r)`
- **Where:** `platform/settings.blood:274-275`.
- Checking `d.reset == .Some(r)` and clearing `desk` occur in two separate `with_mutex` calls (unlike `Cleaner.Live.take`, which checks and takes in one lock). `SettingsReset` is not `shareable`, so it is single-threaded today, but combining the comparison and clear into one `with_mutex` call eliminates the TOCTOU pattern.

### N3: Minor lint advice in `t0080`
- `blood lint` reports `regressions.settings.reset: advice lint[unused_needs]: needs { std.sys.Random } is never used` (since `reset` provides `std.sys.Random.Count` internally).

### N4: Full-size cut-first-write nuance in `docs/settings.md`
- On a full-size `4,096`-byte file consisting of `fresh(.Extensions)` + `3,072` zeros, `find(.Extensions)` returns `.Nothing` (`.Off`/`.Already`), not `.Damaged`. That is structurally unavoidable because the byte pattern is identical to an all-zero `4,096`-byte file after `forget_setting(.Extensions)`; `docs/settings.md` could state that full-size files are judged per setting while short files are judged as a whole.

## Checklist Verification

1. **Damaged file never treated as "nothing was changed":** **FAIL (F1)** — all-zero files and initial reads of short cut-first-write files report `Damaged`, but `forget_setting(t)` on a short cut-first-write (`>= 1,024` bytes) silently flips other settings from `Damaged` to `Off`/`Already`.
2. **Confirmed reset (`SettingsReset`):**
   - Scope (`refused_size()`): **PASS** — only short non-`unreserved` files (`0 < len < 4,096 && !unreserved`); sound, empty, full-size, cut-first-write, longer, and unreadable files are refused.
   - Ticket one-use / replacement / wrong-ticket invalidation: **PASS** (note N2 for single-lock atomicity).
   - Cuts with sectors in any order during `empty_file()`: `empty_file()` itself zeros `0..size` and flushes before `fill_up()`, so no cut of `empty_file()` alone revives an `Open`/`On`/`Stuck` record; **FAIL (F1, path 2)** when an out-of-order cut in Step 1 leaves a short `unreserved` prefix containing `fresh(other)` and the user follows the only remaining path (`forget_setting`).
   - Lock and elevation: checked first in `damaged()`; `reset(r)` re-checks elevation after ticket check but omits `Registry.unlocked()` (N1).
3. **`tools/allowlist.blood` rows:** **PASS** — only `platform/registry.blood` may declare or call write/broadcast symbols (`RegSetValueExW`, `RegDeleteValueW`, `RegFlushKey`, `SendMessageTimeoutW`, `SettingsApi.{set_value, delete_value, flush_key, set_pointer, tell}`). `SystemParametersInfoW` is shared with `platform/win.blood` strictly for read-only `User32.get_params` (whose wrapper is also restricted to `platform/registry.blood`). `RegQueryValueExW` (`platform/win.blood`) and `user32` (`platform` libs) are exact and in use. `SETTINGS_UNLOCKED` is `false` in `platform/registry.blood`.
4. **`docs/settings.md` and `Regression-Change`:**
   - `Regression-Change` trailer in `39d624b` is accurate: the two unfinished-first-write cases removed from `t0074` moved to `t0079` with stronger damage assertions on `.Mouse`, though moving from `.Hidden` to `.Mouse` and omitting an `other`-setting assertion missed F1.
   - `docs/settings.md:35` is falsified by F1.
5. **Gates and Mutants:**
   - `just check-all` (run once in scratch export via `heavy.sh`): **PASS** (exit 0; `blood check`, `blood lint`, `blood test` `397 passed, 0 failed`, `formal/gate` `4 passed, 0 failed`, all `ezt.exe` gates OK).
   - 15 mutants (none touching `SETTINGS_UNLOCKED`): **15/15 KILLED**.

## Mutant Table (15/15 KILLED)

| ID | File | Mutation | Result | Caught By |
| --- | --- | --- | --- | --- |
| M1 | `platform/records.blood` | `find`: `unreserved(...)` returns `.Nothing` instead of `data.is_empty()` | KILLED | `t0079` (`told_and_given_up`, short-file cut) |
| M2 | `platform/records.blood` | `find`: short `unreserved` returns `.Nothing` instead of `.Damaged` | KILLED | `t0079` (`told_and_given_up`, short-file cut) |
| M3 | `platform/records.blood` | `fill_up`: no-op when `size < SETTINGS_BYTES` | KILLED | `t0079` (short-file cut, `told_and_given_up`) |
| M4 | `platform/records.blood` | `refused_size`: relax `data.len() > SETTINGS_BYTES` check | KILLED | `t0080` (sound/new/longer/unreadable) |
| M5 | `platform/records.blood` | `refused_size`: drop `data.len() == SETTINGS_BYTES` check | KILLED | `t0080` (sound/new/longer/unreadable) |
| M6 | `platform/records.blood` | `refused_size`: drop `unreserved(...)` check | KILLED | `t0080` (sound/new/longer/unreadable) |
| M7 | `platform/records.blood` | `empty_file`: skip zeroing `0..size` before `fill_up()` | KILLED | `t0080` (refused file reset, sector-cut reset) |
| M8 | `platform/records.blood` | `empty_file`: call `fill_up()` before zeroing `0..size` | KILLED | `t0080` (sector-cut reset) |
| M9 | `platform/settings.blood` | `SettingsReset.Live.damaged`: drop leading `clear(desk)` | KILLED | `t0080` (question asked first / ticket voided) |
| M10 | `platform/settings.blood` | `SettingsReset.Live.damaged`: drop `if !Registry.unlocked()` | KILLED | `t0080` (question asked first) |
| M11 | `platform/settings.blood` | `SettingsReset.Live.damaged`: drop `not_high()?` | KILLED | `t0080` (question asked first) |
| M12 | `platform/settings.blood` | `SettingsReset.Live.reset`: drop `not_high()?` | KILLED | `t0080` (question asked first) |
| M13 | `platform/settings.blood` | `SettingsReset.Live.reset`: drop `clear(desk)` (reusable ticket) | KILLED | `t0080` (question asked first) |
| M14 | `platform/settings.blood` | `SettingsReset.Live.reset`: clear `desk` only on matching ticket | KILLED | `t0080` (question asked first) |
| M15 | `platform/settings.blood` | Call `SettingsApi.set_value` outside `platform/registry.blood` | KILLED | `ezt.exe check deletion-gateway` |

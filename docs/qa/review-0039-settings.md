# Review 0039: The four reversible settings

Verdict: FAIL
Reviewed-Commit: 051a623b9aec6f2c9c6aec9831bd34f230c71211

Reviewed the diff `5a656ab..051a623b9aec6f2c9c6aec9831bd34f230c71211` on branch `feat/settings` in a clean scratch export (`_scratch/prover`, deleted after review). `SETTINGS_UNLOCKED` remained `false` throughout all tests and mutants; no registry write, delete, `SystemParametersInfo` set, or broadcast was ever executed.

The table, lock, Win32 FFI bindings, shared journal/settings store, and crash/power-cut recovery are solid (`just check-all` passed 249/249 Blood tests + 11/11 harness tests; 15/16 mutants killed). The commit fails on one contract-violating state-machine bug in `undo` where a stale `Answer { keep: true, seen }` silently ignores both `seen` and `keep: true` and restores the registry anyway.

## Findings

### F1 [blocker] `platform/settings.blood:210-223` — `undo` ignores a stale `Answer { keep: true, seen }` when live returns to `ours_or_earlier`, overwriting Windows instead of returning `.Conflict`

- **Evidence:** `docs/safety.md:91`, `docs/settings.md:33`, and `platform/settings.blood:52` all state that a user's conflict `Answer` holds **only while the live values are still `seen`**. However, `undo` gates `match answer` inside `if !ours_or_earlier(r, now)`:
  ```blood
  let now = live(t)?
  if !ours_or_earlier(r, now) {
      match answer {
          .None => return .Conflict(now),
          .Some(a) => {
              if a.seen != now { return .Conflict(now) }
              if a.keep { advance(mut r, .Closed)?; return .Kept }
              ...
  ```
  If `.Dark` is `.On` (`before = [1, 1]`, `after = [0, 0]`), a conflict shows `seen = [.None, 0]`, the user chooses **`Answer { keep: true, seen: [.None, 0] }`**, and another program sets spot 0 back to `0` (`now = [0, 0]`) before `undo` runs, `ours_or_earlier(r, now)` is `true`, so `answer` is skipped completely: `undo` **ignores `a.seen != now` and ignores `a.keep == true`**, writes `[1, 1]` over `[0, 0]`, and returns `.Restored`.
  Reproduced live in a scratch test against `_scratch/prover` (`assert res is .Restored && values(p, .Dark) == earlier(.Dark)[1]` passed, exit 0).
- **Fix:** Check `answer` before `ours_or_earlier`: if `answer is .Some(a)` and `a.seen != now`, return `.Conflict(now)` unconditionally (and if `a.seen == now && a.keep`, advance to `.Closed` and return `.Kept`). Add a regression in `regressions/t0073_setting_conflict_tests.blood` covering `Answer { keep: true, seen: foreign }` when live has changed back to `on(t)`.

---

## Detailed Checklist

### 1. The table (`core/tweak.blood`, `docs/settings.md`)
- **Show extensions (`.Extensions`):** `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced` `HideFileExt` (`REG_DWORD = 4`, on `0`, before absent/`0`/`1`; policy `Explorer\NoFolderOptions`). Exact match to Microsoft docs; does nothing more.
- **Show hidden items (`.Hidden`):** same key, `Hidden` (`REG_DWORD = 4`, on `1`, before absent/`0`/`1`/`2`; policy `Explorer\NoFolderOptions`). `ShowSuperHidden` is never touched (also pinned in `settings_gate_tests.blood`). Exact match.
- **Dark mode (`.Dark`):** `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize` `AppsUseLightTheme`, `SystemUsesLightTheme` (`REG_DWORD = 4`, on `0`, `0`, before absent/`0`/`1`; contrast check `SPI_GETHIGHCONTRAST = 0x42` / `HCF_HIGHCONTRASTON = 1`; policies `Explorer\NoThemesTab`, `System\NoDispAppearancePage`, `System\NoColorChoice`). Exact match.
- **Mouse acceleration off (`.Mouse`):** `HKCU\Control Panel\Mouse` `MouseSpeed`, `MouseThreshold1`, `MouseThreshold2` (`REG_SZ = 1`, on `"0\0"` each, before absent or 1–4 decimal digits; `SPI_SETMOUSE = 4` with `[threshold1, threshold2, speed]` and `SPIF_SENDCHANGE = 2`, never `SPIF_UPDATEINIFILE`). Exact match to Microsoft docs.

### 2. Undo exactness and state machine
Per setting, two 512-byte slots (`slot = seq % 2`) hold sealed records (`magic`, `seq`, `tweak`, `state`, `user SID`, `before[]`, `after[]`, zero padding, `xxh64`), with `unseal` verifying exact byte equality against `seal(r)` plus `known(t, before)` and `known(t, after)`.

```text
[Nothing / Clean(Closed)]
   -- turn_on: save(Open) --> [Clean(Open)]
       -- apply_all OK, advance(On) ------------> [Clean(On)]
       -- apply_all fails -> roll_back:
            advance(Stuck) --> [Clean(Stuck)]
            -- put_back OK, advance(Closed) ----> [Clean(Closed)]
            -- put_back fails ------------------> [Clean(Stuck)]
       -- crash before advance(On) -> recover():
            roll_back (same as above, once) ----> [Clean(Closed) | Clean(Stuck)]

[Clean(On) | Clean(Open) | Clean(Stuck) | Hurt(non-Closed)]
   -- undo: (conflict check; see F1!) -> advance(Open) -> put_back
       -- OK, advance(Closed) ------------------> [Clean(Closed)]
       -- fail, advance(Stuck) -----------------> [Clean(Stuck)]
   -- undo(keep: true, seen == now): advance(Closed) -> [Clean(Closed)] (no reg write)

[Damaged (both slots bad, non-consecutive seq, or Closed next to damage)]
   -- forget_setting: empty_slots --------------> [Nothing] (no reg write)
```

- **Can `before` ever be overwritten by our own `on` value?** No. `vacant()` allows `turn_on` only from `.Nothing` or `.Clean(.Closed)`, rejecting `.On` (`Already`), `.Open`/`.Stuck`/`.Hurt` (`Unfinished`), and `.Damaged` (`Damaged`), and `turn_on` rejects `before == after` (`Already`). Advancing from `.Hurt(r)` writes `r.seq + 1` into the *damaged* slot first, preserving the valid record until flush succeeds.
- **Exactness:** Absent, typed, mixed, second run, restart, crash at every disk/registry op, power cut with any subset of unflushed registry values + partial record write, and another user's SID are all exact and tested (`t0071`–`t0074`), except for F1 on stale `Answer`.

### 3. Lock and native calls (`platform/registry.blood`, `platform/win.blood`, `platform/settings_gate_tests.blood`)
- **Lock:** `SETTINGS_UNLOCKED` is `priv const = false` in `platform/registry.blood` and checked first in `change`, `flush_keys`, and `tell_programs` (and in `may_change`). `SettingsApi` is private to `platform`, and `settings_gate_tests.blood` pins its single home, all 5 calls, `lock < table < open < write` order, and banned creation/deletion/restart symbols. No way around the lock.
- **Wrong table entry:** `change()` resolves `spot_of(t, spot)?` and requires `s.permits(v)` before `open_user_key(s.key, CHANGE)`; `t0070` pins all 7 table entries.
- **Win32 calls verified:** `CURRENT_USER = -2_147_483_647` (`0xFFFFFFFF80000001`), `LOOK = 0x101` (`KEY_QUERY_VALUE | KEY_WOW64_64KEY`), `CHANGE = 0x103` (`+ KEY_SET_VALUE`), `RegOpenKeyExW` (never creates keys; error `2` → `Missing`), `RegQueryValueExW` (preserves raw bytes without auto-NUL; `2` → `.None`, `234` → `Unexpected`), `RegSetValueExW`, `RegDeleteValueW`, `RegFlushKey` (with `LOOK` = `KEY_QUERY_VALUE`), `HIGHCONTRASTW` (16 bytes on x64, `SPI_GETHIGHCONTRAST = 0x42`), `SPI_SETMOUSE = 4` (`[threshold1, threshold2, speed]`, `SPIF_SENDCHANGE = 2`), `SendMessageTimeoutW` (`HWND_BROADCAST = 0xFFFF`, `WM_SETTINGCHANGE = 0x1A`, `L"ImmersiveColorSet"`, `SMTO_ABORTIFHUNG = 2`, 200 ms, `Cell` = `DWORD_PTR`), `TokenUser` (`TOKEN_USER` 16-byte header + SID at offset 16, `1..15` subauthorities, length check `size == 24 + 4 * sub_count`).

### 4. `recover` at startup
- Acts only on `.Clean(.Open)` (an interrupted `turn_on` or `undo` that crashed before finishing and before reporting success). Never touches `.On`, `.Stuck`, `.Hurt`, `.Damaged`, `.AnotherUser`, `.Policy`, `.Contrast`, `.Elevated`, or locked runs.
- Marks `.Stuck` before calling `put_back`, so recovery is attempted at most once and never loops. Checks `ours_or_earlier` and re-reads before every write, so a third-party value fails `Why.Changed` without overwriting it.
- **Inherent residual:** If `turn_on` crashed right before `advance(.On)` (so disk is still `.Open` while registry already holds `after`), `recover` cannot distinguish that from a user who manually switched Windows to `after` before restarting, and rolls `after` back to `before` once (reporting the result).

### 5. Shared store code (`platform/store.blood`, `platform/native/journal.c`)
- Inspected exact diff from `5a656ab`: `ez_journal_at` rejects `what < 0 || what > 2` and hardcodes `0 → L"journal"`, `1 → L"ezcleaner"`, `2 → L"settings"`, keeping identical relative `NtCreateFile`, `FILE_OPEN_REPARSE_POINT`, `share = 0`, and `FILE_NON_DIRECTORY_FILE`/`FILE_DIRECTORY_FILE` flags. `store.blood` uses identical `hold_with`, `direct`, `ours`, `owned`, `load_file`, `put_file`, and `sync` for both files, with `gate_tests.blood` pinning both `Kept` constants. The journal is **100% as strict as at `5a656ab`**.

### 6. Mutants (16 tested, none on the lock)
Ran via `heavy.sh` with `BLOOD_NO_VERDICT_CACHE=1` against `t007*`, `settings:*`, and `gate:*`: **15 killed, 1 survived**.

| ID | Mutated guard | Result |
| --- | --- | --- |
| S01 | `core/tweak.blood`: `Hidden` permits DWORD `3` | Killed (40/41) |
| S02 | `core/tweak.blood`: `digits` raises byte cap `> 10` to `> 12` (allows 5 digits + NUL) | **SURVIVED** (41/41) — note 1 |
| S03 | `platform/records.blood`: `unseal` drops `seq % 2 != slot` | Killed (40/41) |
| S04 | `platform/records.blood`: `unseal` drops `!known(t, before)` | Killed (40/41) |
| S05 | `platform/records.blood`: `unseal` drops `same_bytes` / checksum | Killed (38/41) |
| S06 | `platform/records.blood`: `find` accepts non-consecutive `seq` | Killed (40/41) |
| S07 | `platform/records.blood`: `alone` trusts `Closed` next to damage | Killed (40/41) |
| S08 | `platform/records.blood`: `mine` ignores another user SID | Killed (40/41) |
| S09 | `platform/settings.blood`: `turn_on` skips `save(r)` before `apply_all` | Killed (24/41) |
| S10 | `platform/settings.blood`: `swap` skips read-back verification | Killed (40/41) |
| S11 | `platform/settings.blood`: `roll_back` skips `advance(.Stuck)` | Killed (39/41) |
| S12 | `platform/settings.blood`: `roll_back` skips `ours_or_earlier` | Killed (39/41) |
| S13 | `platform/settings.blood`: `put_back` writes forward instead of reverse | Killed (40/41) |
| S14 | `platform/settings.blood`: `undo` skips `a.seen != now` | Killed (40/41) |
| S15 | `platform/settings.blood`: `undo` skips `!known(t, now)` on `keep: false` | Killed (40/41) |
| S16 | `platform/settings.blood`: `vacant` allows `turn_on` from `Stuck` | Killed (40/41) |

### 7. Size and minimality
- Every file is compact and well under 300 lines: `core/tweak.blood` (100), `platform/records.blood` (151), `platform/registry.blood` (171), `platform/settings.blood` (246), `platform/store.blood` (151), `platform/native/journal.c` (39).
- Very little bloat; minor reductions possible without losing any rule: skip `Registry.flush` in `put_back` when zero spots actually changed (`now == r.before`), and optionally share the `find` + `mine` preamble across `tweak_status`, `vacant`, and `undo`.

## Notes (non-blocking)

1. **`S02` survivor (`core/tweak.blood:72`, `t0070`):** `t0070` tests 5 digits *without* NUL (`10` bytes, caught by `n <= 4`), not 5 digits *with* NUL (`12` bytes, caught only by `raw.len() > 10`). Add `[0x31, 0, 0x32, 0, 0x33, 0, 0x34, 0, 0x35, 0, 0, 0]` to `bad` in `t0070`.
2. **`unseal` seq headroom (`platform/records.blood:59`):** `unseal` rejects `seq == std.u64.MAX`, so `find`'s `y.seq + 1` never overflows, but a crafted-and-sealed file with `seq == std.u64.MAX - 1` could wrap/trap on a second `advance` (`r.seq += 1`). Rejecting `seq >= std.u64.MAX - 4` prevents any crafted-file trap.
3. **`flush_keys` single-key assumption (`platform/registry.blood:119`):** Flushes only `spot_of(t, 0)?.key`; true for all 4 v1 settings, and asserting all spots of each tweak share one key in `t0070` (or flushing unique keys) guards future edits.
4. **`user_sid` buffer alignment (`platform/registry.blood:161`):** Uses `Vec<u8>` (256 bytes) for `TOKEN_USER` (`PSID` pointer at offset 0); `Vec<u64>` guarantees 8-byte alignment at the type level.
5. **Conservative `policy_set` (`platform/registry.blood:91-99`):** Treats any existing policy value (even `DWORD 0`) as managed/skipped; strictly safe (under-changes, never overrides policy).

## Commands run

- `sh F:/Trabajo/ezcleaner/.worktrees/_briefs/heavy.sh python .../run_settings_review.py` on `_scratch/prover`:
  - `just check-all`: exit 0 (`blood check`, `blood lint`, `blood test` 249/249 passed, `test_integrate.py` 11/11 OK).
  - 16 non-lock mutants (`BLOOD_NO_VERDICT_CACHE=1`): 15 killed, 1 survived (`S02`).
  - F1 probe (`Answer { keep: true, seen }` when live returned to `on(t)`): reproduced silent restore (exit 0).

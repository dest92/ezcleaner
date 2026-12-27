# Engine Merge Review (`main` into `feat/engine`)

Verdict: PASS
Reviewed-Commit: 19affd8b636c7ddf9b1bbe82f98764c650d71f86

- **Scope:** Merge commit `19affd8b636c7ddf9b1bbe82f98764c650d71f86` (`Merge: 8decac0 b81f8e9`), merging `main` into previously approved `feat/engine` (`8decac0`).
- **Hard limits observed:** `RELEASED = false` untouched in `platform/delete.blood`; exported via `git archive -o` + `tar -xf` into `F:/Trabajo/ezcleaner/.worktrees/_scratch/neon` (with throwaway local `.git` so `ezt` and `formal/gate` stayed inside the export); no real user folders touched; scratch deleted at end.

## 1. Product Diff (`8decac0..19affd8b`)

- `git diff 8decac0 19affd8b636c7ddf9b1bbe82f98764c650d71f86 -- platform`: **empty** (0 lines changed).
- `git diff 8decac0 19affd8b636c7ddf9b1bbe82f98764c650d71f86 --stat -- core`: only `core/guard.blood` (+62 lines), and `git diff main 19affd8b636c7ddf9b1bbe82f98764c650d71f86 -- core/guard.blood` is **empty** (exact copy from `main`).
- No unreviewed product changes landed.

## 2. `tools/allowlist.blood` and `tools/gates.blood`

Every new row was verified against `19affd8b` via `git grep`:

- **Product (`"prod"`) row unchanged:** Nothing a product file (`core`, `platform`, `app`) could misuse got wider.
- **`symbol_allowed_files`:**
  - `"CreateFileW"` and `"CloseHandle"` added `"regressions/run_fakes_tests.blood"` only -> exact and in use (`Reader.open`/`Reader.close` at `regressions/run_fakes_tests.blood:10-11`; scoped to that test file only).
  - `"CreateDirectoryW"` moved from `platform/store.blood` to `["platform/delete.blood"]` -> exact and in use (`platform/delete.blood:15`).
  - `"ez_journal_at"` added to `["platform/store.blood"]` -> exact and in use (`platform/store.blood:12`).
- **`wrapper_allowed_files`:**
  - `DeleteApi.make_dir` -> `["platform/delete.blood"]` -> in use (`platform/delete.blood:44`).
  - `Kernel32.create_file` -> `["platform/handles.blood", "platform/machine_win.blood", "platform/store.blood", "platform/store_tests.blood"]` -> all 4 in use (`handles.blood:23`, `machine_win.blood:139`, `store.blood:74`, `store_tests.blood:128`; removed unused `regressions/run_fakes_tests.blood`).
  - `JournalApi.open_in` -> `["platform/store.blood"]` -> in use (`platform/store.blood:79,84`).
- **`is_allowed_std_ref`:**
  - `"test"` added `"command"` -> in use (`platform/store_gap_tests.blood:21`, `platform/stream_tests.blood:26`).
  - `"regressions"` added `"IoChild"`, `"SpawnOptions"`, `"spawn_io"` -> all 3 in use (`regressions/t0052_killed_clean_tests.blood:44,51,54`), scoped strictly to `regressions`.
  - `"crash"` added `"Clock"`, `"Env"`, `"Random"` -> all 3 in use (`crash/clean.blood:40,82,84,89`, `crash/crash.blood:36`), scoped strictly to `crash`.
- **`pkg_link_allowed` & `allowed_c_calls`:**
  - `platform` `c_sources` added `"native/journal.c"`, `regressions` `libs` added `["kernel32"]` -> both exact and in use.
  - `"platform/native/journal.c"` allows `InitializeObjectAttributes`, `NtCreateFile`, `RtlInitUnicodeString`, `RtlNtStatusToDosError` -> all 4 exact and in use (`platform/native/journal.c:32-37`).
- **Exact capability-set rule (`tools/gates.blood:199-205`) & mutant:**
  - Enforces `regressions/package.blood` declares `caps` equal to `[.Fs, .Clock, .Random, .Process]` (exact length 4 + `all_in`, rejecting extra, missing, substituted, or duplicate caps).
  - **Mutant:** dropped `|| !all_in(four, declared)` at `tools/gates.blood:203` -> **KILLED** (`rc=1`) by `tools.regressions declares exactly its four caps` (`tools/gates_tests.blood:118`). Restored immediately.

## 3. Changed Evals (`Regression-Change`) and `t0043` / `t0052` Build Stores

All 11 `Regression-Change` trailers in `19affd8b` match the exact diffs and weaken no assertion:

- `regressions/package.blood`: adds `CreateFileW`/`CloseHandle`/`kernel32`, `caps: [.Fs, .Clock, .Random, .Process]`, `.Random`/`.Scheduler` in `test_caps`, and `.Random` on `platform` test dep.
- `scan_fakes_tests.blood`, `t0020`, `t0030`, `t0031`, `t0034`, `t0036`: `platform.Native` bundle and `open_dir(..., id)` with real listed `id_in(...)` helper; `t0036` also checks `\n    caps: [.Fs, .Clock, .Random]\n`.
- `canary_tests.blood` -> `canary_fakes_tests.blood`: 100% pure rename for the regression filename gate.
- `cleaner_fakes_tests.blood`: `std.sys.Random.Count.bytes` drops obsolete `fails { std.os.Errno }`.
- `t0043_crash_tests.blood` & `t0052_killed_clean_tests.blood`:
  - **Store clash removed:** `t0043` uses `--slot t0043` and `t0052` uses `--slot t0052`, keeping both builds isolated from each other and from `tools.main`'s default store during `just check-all`.
  - **Failure visibility:** both capture `run_status` and assert `"${built.stdout}${built.stderr}" == ""` when `built.status != Code { 0 }`, printing the compiler diagnostic on failure; `t0052` also preserves all manifest, journal-page, disk, reopen, zero-replay, and 10-story assertions while moving `fill()` out of `crash/clean.blood` (atomic `manifest.new` -> `manifest` handshake via `ready`).

## 4. `just check-all` Gate

Ran `sh F:/Trabajo/ezcleaner/.worktrees/_briefs/heavy.sh just check-all` on the clean export of `19affd8b`:

- `blood check`: `ok: check`
- `blood lint`: exit 0 (2 pre-existing `advice` findings on `tools.check_std_allowlist` / `tools.is_allowed_std_ref`, 0 warnings/errors)
- `formal/gate`: `ok listed=0 picked=4 executed=4 passed=4 failed=0`
- `ezt check`: all 10 gates passed (`deletion-gateway`, `toolchain`, `just-recipes`, `features`, `spec-names`, `file-size`, `line-endings`, `architecture`, `regressions`, `links`: all `OK`)
- `blood test`: `ok listed=0 picked=346 executed=273 passed=346 failed=0 skipped=0 refused=0 cached=73`

## 5. Non-Blocking Notes

1. **`regressions/t0043_crash_tests.blood:26`:** Unlike `t0052:105`, `t0043` does not follow `if built.status != Code { 0 } { assert "${built.stdout}${built.stderr}" == "" }` with `assert built.status == std.sys.Exit.Code { code: 0 }`. A compiler error still prints and fails, and a silent non-zero exit still fails immediately on missing `crash.exe`, so adding that second line is purely a clarity improvement.
2. **Pre-existing unused `main` entries in `tools/allowlist.blood`:** `symbol_allowed_files("CreateFileW")` still includes `"platform/store.blood"` (now calls `Kernel32.create_file`), and `wrapper_allowed_files("JournalApi", ...)` still lists old `"make_dir"` and `"open"` entries from before `journal.c`. Neither was added by this merge or widens product access.
3. **Cold-cache `tools.integrate*` timeout under parallel `just check-all`:** On a completely cold test cache under parallel `formal/gate` + `blood test`, git-heavy `tools.integrate*` tests (from `main`) can brush the default 30s test timeout; with warmed cache or less contention `just check-all` passed 346/346 in 28s.

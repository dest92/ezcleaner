Verdict: FAIL
Reviewed-Commit: 5f0e63cbbd022dfac1665773ae8d8d5a70d06e35

# Review 0033: tools closing check

Scope: `chore/gates` at `5f0e63cbbd022dfac1665773ae8d8d5a70d06e35`; diff examined from
`353fd89` to `5f0e63cbbd022dfac1665773ae8d8d5a70d06e35`. Scratch work was under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-7/`; no product process, network,
deletion, or real test was run.

## 1. Review 0030 reproductions

All requested reproductions pass:

- **B1 `std.os` in tests/crash/regressions**: refused on all three rows.
  - `platform/evil_tests.blood` with `std.os.Libc`/`std.os.unlink`:
    `'std.os.Libc' not in reviewed std allowlist (test)` and
    `'std.os.unlink' not in reviewed std allowlist (test)`.
  - `crash/evil.blood` with `std.os.Libc`/`std.os.unlink`: refused on row `crash`.
  - `regressions/evil_tests.blood` with `std.os.Libc`/`std.os.unlink`: refused on row
    `regressions`.
  - `ezt check deletion-gateway` exits 1 for each.
- **B2 wrapper calls from a second file**: refused for all three requested calls.
  `platform/evil.blood` calls `DeleteApi.dispose`, `DeleteApi.hold_at` and
  `Kernel32.create_file`; `ezt check deletion-gateway` exits 1 with:
  `platform/evil.blood:4: 'DeleteApi.dispose' forbidden here.`,
  `platform/evil.blood:8: 'DeleteApi.hold_at' forbidden here.`,
  `platform/evil.blood:12: 'Kernel32.create_file' forbidden here.`
- **B3 accepted**: `ez_wait_for_frame` is owned by `app/main.blood`; the merged current
  `feat/ui` copy has no diagnostic for it (only the other new false refusals below).
- **B4 accepted**: the `rfind("\\")` path in current `feat/engine` is now a note, not an error:
  `regressions/run_fakes_tests.blood:199: note: 'Fs.make_dir_all' in test file (verify TempDir scope).`

Item 1 passes.

## 2. False refusals with newest branch commits

Each branch was merged into a scratch copy of `chore/gates`, then `ezt check all` was run:

- **main** `99fa6ae9b91f9a77aae1a3ccbb6e4e2a3cb3c6fc`: already an ancestor of the scratch
  `chore/gates` copy; `ezt check all` exits 0, all ten gates OK (only expected test notes).
- **feat/ui** `07c0a2de20ad2907ce42170fc0e1e4855a456614`: merged cleanly into scratch
  `chore/gates`; `ezt check all` exits 1 with false refusals on valid branch code:
  - `app/files.blood:157,163,164` and `app/look.blood:94`: `std.num.min` not allowed (prod
    row currently allows only `std.num.max`).
  - `app/path.blood:122,128`: `std.Map` / `std.Map.new` not allowed (pure std collection).
  - `app/path_tests.blood:8,43`: `std.text.push_char`, `std.text.Char`,
    `std.text.from_utf8_lossy` not allowed in the test row, while the prod row already allows
    those text helpers.
  - `app/main.blood:13,15` and `app/native.c:116-119`: the new valid native wrappers
    `ez_deny_timer` and `ez_holds_timer` and the C call `GetHandleInformation` are not in the
    owner/C allowlists.
- **feat/engine** `d12f9cf15de9485a7c285c90a74fc55821099d47`: merged into scratch
  `chore/gates` with two conflict resolutions (`workspace.blood` unioned to keep `tools` and
  add `crash`; `regressions/package.blood` kept the engine test caps/deps). `ezt check all`
  exits 1 with false refusals on valid branch code:
  - `platform/stream_tests.blood:26`: `std.sys.command` not in the test row (the row already
    allows `std.sys.argv_command`, `Command`, `run_batch`).
  - `regressions/t0050_foreign_marks_tests.blood:39`: `std.text.join` not in the regressions row.
  - `regressions/t0052_killed_clean_tests.blood:28,44`: `std.Malformed`, `std.Overflow`,
    `std.num.parse_u64` not in the regressions row.
  - `regressions/cleaner_fakes_tests.blood:58`: `std.os.Errno` not in the regressions row.
  - `crash/clean.blood:40,41,44,46,97,97,103` and `crash/crash.blood:35`: `std.sys.Clock`,
    `std.time.Timestamp`, `std.sys.Random` and `std.os.args` not allowed in the crash row.
  The previous B4 line 199 is only a note now. Separate integration/naming gaps on this merge
  (`regressions/package.blood` architecture caps; `regressions/canary_tests.blood` invalid
  eval filename; `crash/clean.blood:88` `Fs.make_dir_all`) are not counted as false refusals.

Item 2 fails: the newest `feat/ui` and `feat/engine` commits have multiple valid-code false
refusals even after merging into `chore/gates`.

## 3. Diff 353fd89..5f0e63cbbd022dfac1665773ae8d8d5a70d06e35

Only four files changed: `tools/allowlist.blood`, `tools/gateway.blood`,
`tools/gateway_tests.blood`, and `formal/gate/gate_tests.blood`.

- **No accidental loosening found.** The allowlist additions add the missing
  `ez_wait_for_frame`, the test/regressions/crash std rows, the wrapper-owner table, and make
  `top_pkg` apply the allowlist by top-level package. These are tightening or targeted repairs,
  not removed checks.
- **Raw identifiers**: the tokenizer emits `std.r#test` as `std . Other("r") Other("#") test`;
  `check_std_allowlist` unwraps `r#` only to apply the same row check. Actual probe files:
  `platform/raw_tests.blood` with `std.r#test.TempDir.with_prefix("ezc")?` gives
  `deletion-gateway: OK`; replacing it with `std.r#os.Libc` and `std.r#os.unlink` gives
  `std.os.Libc` and `std.os.unlink` refusals (`deletion-gateway` exit 1). `blood test tools`
  passes all 36 gateway/tool tests.
- **One-line formal gate change**: `formal/gate/gate_tests.blood:37` changed the home lookup
  from `std.os.env` to the equivalent `std.sys.Env.var("USERPROFILE") ?? ... HOME`, keeping the
  `elan/bin/lean.exe` fallback and all `lean()`/mutant logic unchanged. Running
  `blood test` in `formal/gate` executed 4/4 tests and passed, including the Lean proof/axiom
  test and the weakened-guard mutant suite (so Lean still runs and mutants are still killed).

Item 3 passes.

## 4. Integration

`git diff 353fd89..5f0e63cbbd022dfac1665773ae8d8d5a70d06e35 -- tools/integrate.blood
tools/integrate_tests.blood tools/integrate_adv_tests.blood` is empty. Integration was not
rerun and is unchanged as requested.

## Commands and results

- `sh _briefs/heavy.sh blood build tools.main -o target/tools/ezt.exe` in scratch copy: exit 0.
- `ezt check deletion-gateway` for B1, B2, and raw-identifier probes: exit 1 as listed.
- `ezt check all` on clean `chore/gates`: exit 0; all ten gates OK.
- `ezt check all` on merged main: exit 0; on merged `feat/ui`: exit 1 with false refusals;
  on merged `feat/engine`: exit 1 with false refusals.
- `sh _briefs/heavy.sh blood test tools`: `passed=36 failed=0 refused=0`, exit 0.
- `sh _briefs/heavy.sh blood test` in `formal/gate`: `passed=4 failed=0 refused=0`, exit 0.
- `git diff` for integration files: empty.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26. Scratch work under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-7/`.

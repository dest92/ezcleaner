Verdict: FAIL
Reviewed-Commit: e5d4f1ad4e4203560cebc889d0054ea4ccdee141

# Review: project skills (docs/skills)

## Findings

### F1 (High) - The committed testing example does not compile: `half` is undefined

- `.claude/skills/blood-testing/examples/layers_tests.blood:38` and `:43` call `half(...)`, but no `half` definition is present in the file or anywhere in the repo.
- `.claude/skills/blood-testing/SKILL.md:8` claims the example "passed with Blood 0.0.23 in a scratch workspace outside the repo".
- The same undefined name appears in the SKILL snippet at `.claude/skills/blood-testing/SKILL.md:69` and `:74`.

Reproduction, copying the committed example unchanged into a scratch package outside the repo:

```text
cd C:/Users/matug/AppData/Local/Temp/ezc-review-skills/standalone_testing
blood check
# exit 1
# [load] rejected unbound_name: half (layers_tests.blood) at layers_tests.blood:38:12
# [load] rejected unbound_name: half (layers_tests.blood) at layers_tests.blood:43:12
blood test
# exit 2
# refused request: [load] rejected unbound_name: half ...
```

After adding `namespace tst` / `fn half(n: u64) -> u64 { n / 2 }` in a scratch helper file and a package manifest with `test_caps: [.Fs, .Env, .Clock]`:

```text
blood check   # exit 0, ok: check
blood test    # exit 0, listed=0 picked=5 executed=5 passed=5 failed=0 skipped=0 refused=0
```

Impact: an agent copying the skill's test example or property-test snippet writes a test that cannot compile until it invents the missing helper. The example also contradicts the author's brief requirement to compile every included snippet in a scratch package.

Eval ID: none (docs-only change; no regression eval is appropriate for this example fix). Fix: add the helper (or an explicit placeholder/label) to the example and re-verify the file in a scratch package.

### M1 (Minor) - `--all-errors` behavior could not be reproduced

- `.claude/skills/blood-lang/SKILL.md:14`: "`--all-errors` lists more than the first refusals; a parse error still stops at the first."

In Blood 0.0.23 on this workspace, default `blood check` already listed all tested refusals (two separate type-mismatch definitions, 30 type-mismatch definitions, two unbound names, and multiple errors across different functions); adding `--all-errors` produced identical output. Parse/load errors (`let mut`, unbound name) stopped at the first error both with and without the flag. Recheck or reword the claim if it applies only to a different diagnostic class.

### M2 (Minor) - `basics.blood` "compiled and tested" cannot be reproduced from the file alone

- `.claude/skills/blood-lang/SKILL.md:8` says every snippet and `examples/basics.blood` compiled and tested.
- Copying `examples/basics.blood` into a scratch package with `blood check` succeeds, but `blood test` exits 2 (`refused : no matching tests`) because the file contains no `test` blocks, and `blood build` exits 2 (`package.blood has no entry field`) because it is a library snippet file. Not a safety issue; the verification wording should say what was actually run or the example needs a test/entry harness.

## Verified claims (>= 12 reproduced)

Unless noted, each check was run with Blood 0.0.23 in a scratch package/workspace under `C:/Users/matug/AppData/Local/Temp/ezc-review-skills/` outside the repo.

- `blood test` runs only reached tests: with a passing test and an unvisited `fn broken_unreached() -> u64 { true }`, `blood test` exited 0 while `blood check` exited 1 (`type_mismatch`).
- Syntax/load diagnostics: `let mut` -> `old_syntax`; `as` -> `syntax_error`; `/* */` -> `syntax_error`; `"a" + "b"` -> `invalid_operator`; bare `Some(1)` -> `unbound_name` with `.Some(x)` hint; `$$` string literal equals `$`.
- Ownership/effects diagnostics and fixes: `convention_mismatch`, `use_after_move`, `moved_read_param`, `cannot_mutate_immutable_borrow`, `view_escapes` (both `v[0].clone()` and `-> view str` compile), `type_mismatch: expected view u64, found u64` (fixed by `m.get_cloned(k) ?? 0`), `aliased_loop_source`, `untyped_literal` (ambiguous binding; `let x: u64 = 0` compiles), `type_mismatch: expected u32, found u64` (`.to_u32()`), `unhandled_failure`, `service_wiring`, `dot_call` (`.first` missing), `v[i]` out of bounds traps at runtime.
- `provide { std.sys.Fs }` -> `unsupported construct: provide`; `provide { std.sys.Env, std.sys.Fs }` likewise; `needs { Sizer.Zero }` -> `effect_kind_mismatch`; a package's own service/layer pair compiles.
- Caps: `@derive(Copy)` on a `str` field -> `invalid_copy`; valid cap names match the skill list (`.Ffi` is rejected with the same list); `caps: []` rejects `.Stdio`/`.Scheduler`; omitted caps allows UI FFI; dependency cap refusal is exactly `dependency 'depfs' requires capability .Fs, not granted in Dep` and succeeds once `Dep { caps: [.Fs] }` and the caller's own caps cover it; worker example fails without `.Scheduler` (`cannot provide std.tasks.PoolTasks`) and passes with it.
- Lints: `empty_catch_swallow` fires for `()` and `""` catch arms; `unmarked_copy` advises `@derive(Copy)`; `unwired_export` fires for a `pub` helper called only from tests in a package with a `main`; `blood lint` on clean `basics.blood` is 0 findings.
- blood-ui examples: with the skill's manifest snippet and a copy of `package.lock`, `app.blood` + `app_tests.blood` + `runner_tests.blood` checked, 3 tests passed, and `blood build uix.main -o app.exe` succeeded (PE subsystem 2, Windows GUI); `worker.blood` + `worker_tests.blood` checked, 1 test passed, and `blood build uix.bg.main -o worker.exe` succeeded; the UI cache note `test verdict cache disabled ... invalid include or library search directories` appeared while tests still passed; `blood map` confirms `View.label(text)`, `View.text(key, text, style)`, `ui.kit` signatures and `progress_bar` width `0.0` fill path.
- blood-win32: `SHQueryRecycleBinW` example checks, tests (2 passed, real read-only call), builds `win.main`, and runs (`items=0 bytes=0`, exit 0); `std.mem.size_of<RbInfo>() == 24` test passes; missing `ffi.symbols` entry: check exits 0 but test/build report `ffi.symbols does not admit C symbol SHQueryRecycleBinW`; missing `shell32` lib: check exits 0 but build fails with `lld-link: error: undefined symbol: SHQueryRecycleBinW`; adding `Shell32` to `main` needs fails with `a program entry cannot list ... in its own needs`; another package without `allow_ffi` fails `cannot provide win.Shell32: package does not declare capability .Ffi`, and with `Dep { name: "win", caps: [.Stdio], allow_ffi: true }` checks and builds; `.Ffi` in caps is rejected; UTF-16 `std.utf8_to_utf16_nul`/`std.utf16.utf16_to_utf8_strict` signatures exist.
- blood-testing: `blood test platform` passes (1 test); `-k` no match and no matching tests exit 2; `--list` works; `@target(os: "windows")` accepted; MemFs link/lstat/remove_tree test passes; TempDir + Clock tests pass under `test_caps`; not consuming linear TempDir fails `linear_not_consumed`; `provide { std.sys.Env, std.sys.Fs }` refused; seed property runs `cases=8`; failing tape property shrinks and emits `bt1_...` tokens and a `--replay` rerun line; `verify.property(seed: 494, trials: 200)` compiles/runs after `blood pkg lock --offline` (local cache); regression naming/trailer conventions match `regressions/t0000_links_are_detected_tests.blood`, `docs/rdd.md` and `scripts/integrate.py`.
- qa-review-checklist: all relative links resolve (`AGENTS.md`, `docs/rdd.md`, `docs/team.md`, `docs/features.json`, `docs/specs/TEMPLATE.md`); every SKILL.md is 36-92 lines (<120); report name/verdict/reviewed-commit regexes match `scripts/integrate.py`; regression-change trailer and highest-numbered report behavior match the script/docs; no contradiction found with `AGENTS.md`, `docs/rdd.md`, `docs/team.md` or `scripts/integrate.py`.

## Commands and results

- `just check-all` in `F:/Trabajo/ezcleaner/.worktrees/skills` (commit e5d4f1ad4e4203560cebc889d0054ea4ccdee141):
  - `blood check` -> `ok: check` (exit 0)
  - `blood lint` -> `ok: 0 lint findings` (exit 0)
  - `blood test` -> `ok listed=0 picked=3 executed=2 passed=3 failed=0 skipped=0 refused=0 cached=1` (exit 0)
  - `python scripts/tests/test_integrate.py` -> `Ran 11 tests ... OK` (exit 0)
- `blood test platform` -> `ok listed=0 picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0` (exit 0)
- `blood test -k zzz_nomatch` -> exit 2, `refused zzz_nomatch: no matching tests`
- Scratch examples:
  - `lang` (`basics.blood`): check exit 0; test exit 2 (`no matching tests`); build exit 2 (`no entry field`)
  - `testing` (`layers_tests.blood`): check exit 1 (`unbound_name: half`, lines 38 and 43); test exit 2; with `half` helper added: check 0, test exit 0 (5 passed)
  - `ui` (`app.blood`, `app_tests.blood`, `runner_tests.blood`): check 0; test 3 passed; build `uix.main` -> `app.exe`, exit 0
  - `uiworker` (`worker.blood`, `worker_tests.blood`): check 0; test 1 passed; build `uix.bg.main` -> `worker.exe`, exit 0
  - `win32` (`recycle_bin.blood`, `recycle_bin_tests.blood`): check 0; test 2 passed; build `win.main` -> `rb.exe`, exit 0; run exit 0 (`items=0 bytes=0`)
- Line counts: blood-lang 76, blood-testing 92, blood-ui 91, blood-win32 80, qa-review-checklist 36; all relative links resolved.

## Environment

Windows 11 x86-64; Blood 0.0.23 (`blood 0.0.23 (#5451f8f8, store vintage #ce5d0f30)`); just 1.60.0; Python 3.13.2; review date 2026-12-26.

## Evidence still pending

- None blocking. F1 should be fixed and the scratch compile rerun; M1/M2 should be reworded or clarified.

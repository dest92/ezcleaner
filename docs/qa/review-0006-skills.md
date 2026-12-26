Verdict: PASS
Reviewed-Commit: d9dd2fa0671d3ddb1908c1daa4ed205befec77a6

# Re-review: corrected project skills (docs/skills)

Scope: closure of F1, M1 and M2 from `docs/qa/review-0001-skills.md`, plus the lines changed since `e5d4f1ad4e4203560cebc889d0054ea4ccdee141` (tip `d9dd2fa0671d3ddb1908c1daa4ed205befec77a6`).

## Closure of prior findings

### F1 (was High) - closed

`layers_tests.blood:3` now defines `priv fn half(n: u64) -> u64 { n / 2 }`, and `.claude/skills/blood-testing/SKILL.md` includes the same helper before the seed/tape property tests.

Copied every committed example UNCHANGED into scratch packages outside the repo (`C:/Users/matug/AppData/Local/Temp/ezc-recheck/`):

- `testing/layers_tests.blood`: `blood check` exit 0; `blood test` exit 0, `picked=5 executed=5 passed=5 failed=0 refused=0` (MemFs, TempDir, Clock, seed property `cases=8`, tape property `cases=8`).
- Updated `verify.property` snippet as a `test` block with `verify` in `test_deps` (locked offline): `blood check` exit 0; `blood test` exit 0, `picked=1 executed=1 passed=1`.
- `lang/basics.blood`: `blood check` exit 0; `blood test` exit 0, `picked=3 executed=3 passed=3`.
- `ui/` (`app.blood`, `app_tests.blood`, `runner_tests.blood`): `blood check` exit 0; `blood test` exit 0, `picked=3 passed=3`; `blood build uix.main -o app.exe` exit 0.
- `uiworker/` (`worker.blood`, `worker_tests.blood`): `blood check` exit 0; `blood test` exit 0, `picked=2 passed=2`; `blood build uix.bg.main -o worker.exe` exit 0.
- `win32/` (`recycle_bin.blood`, `recycle_bin_tests.blood`): `blood check` exit 0; `blood test` exit 0, `picked=2 passed=2`; `blood build win.main -o rb.exe` exit 0; read-only run exit 0 (`items=0 bytes=0`).

### M1 (was Minor) - closed

The unreproducible `--all-errors` sentence was removed from `.claude/skills/blood-lang/SKILL.md`. Non-blocking wording note: the replacement "A parse or load error stops at the first one" is not exact for load errors—two `unbound_name` load errors in one file were reported together (lines 2 and 3 in a scratch file) while two `old_syntax` parse errors reported only the first. No broken or unsafe guidance results.

### M2 (was Minor) - closed

`.claude/skills/blood-lang/examples/basics.blood` now has three inline tests (`ownership and loop`, `failures`, `text`); unchanged copy passes `blood check` and `blood test` (3 passed) in a scratch package. Non-blocking wording note: "holds the snippets here" is descriptive, not literal (some inline fragments, e.g. the `pub fn main`/`provide` example, are not in `basics.blood`).

## Changed lines since e5d4f1ad4e4203560cebc889d0054ea4ccdee141

- `.claude/skills/blood-ui/SKILL.md`: new Decisions, dark-only theme, Fonts and textures, and worker-cancellation guidance.
  - Signatures checked: `ui.app.Runner.font(mut r, face: u8, spec: str, weight: u8 = 0u8)` (`spec` accepts family or font path), `ui.Window.upload_image(mut sh, rgba: [u8], w: u64, h: u64) -> ui.ImageId`, `ui.View.image(..., size, image: ImageId)`, `ui.ImageId`, `ui.Theme.dark()` all exist.
  - `ui.app.run` has no font parameter; `Runner.font` is the documented registration route.
  - Updated `worker.blood` and `worker_tests.blood` cancellation implementation and tests check, test and build as listed above.
- `.claude/skills/blood-win32/SKILL.md`: missing-lib advice now says to run both `blood test` and `blood build`. Consistent with the earlier reproductions: check alone exits 0; missing symbol is refused by test/build; missing lib fails test (link) and build with `lld-link: error: undefined symbol`.
- `.claude/skills/blood-lang/SKILL.md`, `.claude/skills/blood-testing/SKILL.md`, `.claude/skills/blood-testing/examples/layers_tests.blood`: fixes described above; no regressions found.
- `docs/qa/review-0001-skills.md`: prior QA report, unchanged.

## Structure and repository gates

- SKILL.md line counts after changes: blood-lang 76, blood-testing 96, blood-ui 103, blood-win32 80, qa-review-checklist 36 (all <120).
- All relative links in all five SKILL.md files resolve.
- `just check-all` on tip `d9dd2fa0671d3ddb1908c1daa4ed205befec77a6`: `blood check` ok; `blood lint` 0 findings; `blood test` 3 passed, `refused=0`; `python scripts/tests/test_integrate.py` 11 tests OK; exit 0.

## Environment

Windows 11 x86-64; Blood 0.0.23; just 1.60.0; Python 3.13.2; review date 2026-12-26.

## Evidence still pending

None blocking. The two wording notes (M1 replacement sentence for multi-error load cases; M2 "holds the snippets here") are non-blocking documentation polish.

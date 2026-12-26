Verdict: PASS
Reviewed-Commit: 08c9da643b9fc73055152a7f140ce1de91ad5780

# Review 0035: UI closing check

Scope: `feat/ui` at `08c9da643b9fc73055152a7f140ce1de91ad5780`, diff from
`579cec1`. Scratch copy and probes were under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-ui-9/` (deleted after review). No window,
pointer movement, or real cleanup was performed.

## 1. Review 0034 probes and committed-test mutants

All four probes now pass in a scratch clone at the reviewed commit (`blood test app -k
"review probe 0034"`: `picked=4 executed=4 passed=4 failed=0 refused=0`).

- **F1 numbered collision**: paths with the old literal `…(1)…` gap and the two real
  colliding paths now render three distinct lines.
- **F2 look-alike separators and combining mark**: `app.visible` escapes `U+2215`, `U+FF3C`
  and `U+0301` to `‹U+2215›`, `‹U+FF3C›`, `‹U+0301›`.
- **F3 420x520 fold**: Clean categories 0..5 are all inside the visible `rest` viewport with
  all categories picked; Confirm's `caveat` is above the footer (`caveat.h >= 22`,
  `caveat.y + caveat.h <= footer.y + 0.5`).
- **F4 shrink**: after Down x10 in a 1920x1040 Files list and resize to 420x520, the cursor
  line is inside `[top_pt, top_pt + shown_h]`.

One mutant per fix, run against the committed tests and restored after each run:

| Fix | Mutant in scratch | Committed test | Result |
|---|---|---|---|
| F1 | `in_line` gap back to `…(${number})…` | `no two lines of a list read the same at any width` | fails at `app/path_tests.blood:117` |
| F2 | `HIDDEN` range `0x2215` changed to empty `0x2215..0x2214` | `a look-alike of a separator or a colon, and an accent of its own, are written out` | fails at `app/path_tests.blood:42` |
| F3 | `Fit.squeeze` always returns `0.0` | `all categories, what they add up to and the caveat are in sight at every size` | fails at `app/fit_tests.blood:146` (`436 > 430`) |
| F4 | `Browse.refit` no longer calls `reveal` for cursor/pointed line | `a list that gets shorter keeps the current line in sight` | fails at `app/fit_tests.blood:217` |

## 2. Diff 579cec1..08c9da6 effects

No regression found in the named areas:

- **Delete guard after resize**: `App.resize` only changes the browse refit call; the guard
  path is unchanged. Committed `the delete button waits again when a resize moves it`
  passed in the full app suite.
- **Tab and focus with the cue**: cue rows are decorative and created only in `room`, after
  layout; committed `a cue shows where the page goes on, and is gone at its end`,
  `the keyboard brings a control that is out of sight into view`, `tab reaches every control
  of every screen` and `a resize keeps the place in the list, the keyboard and the screen,
  and clicks nothing` passed. A scratch probe on Tune at 420x520 with a cue active cycled
  every Tab stop, and each focused stop was a real control with `focus_visible()` true, never
  `ui.NO_KEY`.
- **Total on the button against ticked categories**: `clean` still builds the button label
  from `state.total_mb()`, not from the animated `TOTAL` value. A scratch probe checked the
  accessible button text starts with `borrar ${size_text(state.total_mb())},` before and
  after `Pick(3)` (3,4 GB to the updated total) and after resize to 420x520; all matched.
  The committed waiting-button test also continues to speak `borrar 3,4 GB`.
- **560x676 unchanged**: at 560x676 the Clean squeeze is `0.0` at the roomy needs value;
  category rows remain height `46` with a `5 * 46` stride from row 0 to row 5. The committed
  fit tests over the 11 sizes, including 560x676, passed; the new `room` wrapper keeps the
  old geometry when nothing is squeezed. Confirm's caveat is now outside the scrolling rest
  but remains directly under the row area as asserted by
  `all categories, what they add up to and the caveat are in sight at every size`.

## 3. Gates

Ran once in the real UI worktree:

`sh _briefs/heavy.sh just check-all`

- `blood check`: `ok: check`
- `blood lint`: `ok: 0 lint findings`
- `blood test`: `listed=0 picked=189 executed=154 passed=189 failed=0 skipped=0 refused=0 cached=35`
- `python scripts/tests/test_integrate.py`: 11 tests, `OK`

## Accepted, not findings

- Marks in scripts that need combining characters.
- `U+2236` and `U+2572` (later).
- Look-alike letters.
- Frame time and memory when maximized.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26.

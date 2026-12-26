Verdict: FAIL
Reviewed-Commit: 1ebade512f9810d08d40a425e4afbd37e2814e90

# Review 0022: UI

Scope: `feat/ui` at `1ebade512f9810d08d40a425e4afbd37e2814e90` (merge-base `aaf834f`), `core/guard.blood`, `app/*`, `app/native.c`, assets and `regressions/t0022`. Skills read: `qa-review-checklist`, `blood-ui`; `docs/conventions.md` from `docs/conventions` (v1: no elevation, no Windows-managed actions, no Recycle Bin).

## Findings

### F1 (Major) - Surviving guard mutant: removing the `is_late` check passes all 42 tests

`core/guard.blood:44-49` (`Guard.press`) has `let is_late = at_ns >= g.opened_ns + GUARD_NS` and `g.armed = g.ready && is_first && is_late`. I removed only `&& is_late` in a scratch copy; `blood test` stayed green:

```text
ok listed=0 picked=42 executed=41 passed=42 failed=0 skipped=0 refused=0 cached=1
```

Other mutants I ran:

| Mutant | Result |
| --- | --- |
| Drop `is_first` (`ready && is_late`) | 4 failures, including t0022 double/triple and held-enter tests |
| Drop `is_late` (`ready && is_first`) | **0 failures - survives** |
| Drop `g.ready` (`is_first && is_late`) | 1 failure (`t0022 nothing gets through...`) |
| Release ignores `inside` (`g.armed`) | 3 failures, including t0022 outside-release |
| `strike` always releases true | 1 failure (`draw_tests` held-key test) |

Counterexample the suite misses (original returns false; mutant arms and returns true):

```text
let g = core.Guard.open(1_000 * MS)
g.press(0)                     // out-of-order press before the screen opened
g.wake(1_600 * MS)             // ready
g.press(1_200 * MS)            // is_first is true; is_late is false
assert !g.release(true)
```

`regressions/t0022_delete_needs_a_fresh_press_tests.blood:41-46` tests a late event after `wake` only with `pressed_ns == opened_ns`, so `is_first` also rejects it; it never tests a late press after an earlier pre-open/backward press. Add this case to t0022 (or a new regression) and re-run the mutant.

### F2 (Major) - Enabled, focusable links on Clean and Done are no-ops

`app/draw.blood:126` sends `.NotDesigned` from the visible "ver archivos" link on Clean; `app/draw.blood:188` sends `.NotDesigned` from "ver detalle" on Done. `app/state.blood:46,114` defines and discards `.NotDesigned`. Both links are rendered enabled (`app.link(..., true, ...)`, `app/controls.blood:102-120`), are in the Tab order (`tab_stops` counts them), and are underlined controls, but clicking them or pressing Enter/Space changes nothing. `state_tests.blood` even encodes the no-op as expected. Either implement/disable them or do not render them as active controls; add a UI test that activating each yields visible feedback or is not focusable.

### F3 (Major) - Hover and press feedback are suppressed on the Clean and Done primary buttons

`app/main.blood:104-110` computes:

```blood
let is_waiting = !s.can_delete() && scene.eph.hover == app.delete_id(s.screen)
```

`app/controls.blood:28-30` gives `delete_id(screen)` the fixed path `window/root/page/<screen>/footer/main/action`, which is also the path of the primary button on Clean ("borrar 3,4 GB") and Done ("listo"). On both screens `can_delete()` is false because there is no delete guard, so every hover over those primary buttons is treated as a waiting delete button and replaced with `ui.NO_KEY`; `follow_pointer` also sets cursor `.Default` and `press` never tracks the button. The button still activates on click, but its hover ink and held-ink feedback are gone.

Reproduction in a scratch copy: on `showing(.Clean)` and `showing(.Done)`, move to `(200.0, 625.0)`; `w.eph.hover` is the main action id, while `app.touch_of(w, d.state).hover == ui.NO_KEY`; a test asserting non-NO_KEY fails. Restrict the wait suppression to screens that actually have the guarded delete action (`.Confirm` and `.Warn`), and add a hover/press test for Clean and Done primary buttons.

### F4 (Minor) - Waiting delete button has unreadable text and no disabled semantics

`app/controls.blood:48` marks the waiting delete button only visually (`is_waiting`); `app/controls.blood:69-75` draws the face label in `BG` (`#090909`) over the 15% `DIMMED` red stamp image while `app.action` still creates it as an enabled button (`enabled` true). The effective text contrast is about 1.1:1 until the 500 ms wait ends, and the control is not described as `DISABLED` to assistive technology. Ordinary text pairs are fine: INK on BG 15.3:1, SOFT on BG 6.5:1, RED on BG 4.7:1, BG on RED 4.7:1. If the waiting look must stay, make the low-contrast state semantically disabled or keep readable contrast.

### F5 (Minor) - Native resources are process-lifetime and error paths have no timer fallback

`app/native.c:76-77` creates a static high-resolution `HANDLE timer` once and never closes it; `app/native.c:89-104` calls `CreateIconFromResourceEx` for both icons in `dress` and never calls `DestroyIcon`. Both are bounded (one timer; `ez_dress_window` is called once) and measured `HandleCount` stayed 237 over 10 s, so not an unbounded leak, but they should be released at exit/window destruction if the window can ever be recreated. `app/native.c:78-80` returns without waiting if `CreateWaitableTimerExW`/`SetWaitableTimer` fails (e.g. pre-1803 Windows or resource failure); there is no fallback wait, so animation/guard pacing would depend on the runner loop instead. Current Windows 11 26100 works.

## What I verified (and limits)

- **Guard attacks**: in a scratch copy I added tests for double/triple click and boundary presses, press before open and release after, clock backward after wake, held Space/Enter repeats, drag onto/off/back onto the delete button, Tab focus movement during the wait, back-and-forth screen resets, and accessibility `.Activate` during/after the wait. All passed on the original code; F1 is the surviving mutation gap, not an existing guard bypass.
- **Keyboard and focus**: existing tests pass `tab_stops` for every screen (Clean 10, Confirm 2, Done 2, Tune 7, Advanced 7; warning delete disabled until checked), `focus_visible`/`focus_anchor` assertions, role/state announcements (`describe_switch`, `describe_heading`, `SELECTED`/`DISABLED` labels), and Tab/focus movement. F2/F3 are the control defects found.
- **Reduced motion**: `app/main.blood:117` reads `Native.animations_enabled()` and `Motion.touch/react` use zero durations when disabled; `motion_tests` covers the disabled case. Reading Windows `SPI_GETCLIENTAREAANIMATION` was not toggled at OS level in this environment.
- **Text contrast**: computed against BG `#090909`: INK 15.3:1, SOFT 6.5:1, RED 4.7:1, BG on RED 4.7:1, focus ring from the dark theme's text at 0.8 alpha is light. Disabled/waiting state F4 aside, normal text passes.
- **Native C memory/error checks**: `ez_mask` checks index and capacity before `memcpy`; `ez_font` bounds `path[1024]` (`GetModuleFileNameW` capped at 900, suffix under ~40) and checks conversion capacity; `ez_render_in_software` checks API returns; DWM/theme calls are ignored on failure; missing texture data returns an empty `ImageId` after catching inflate/length errors. No memory-safety crash found in builds/runs.
- **Missing assets/fonts and another folder**: copied `app.exe` alone to `C:/Users/<user>/AppData/Local/Temp/ezc-ui-review/noassets/` and launched from a different working directory; process stayed alive, title `ezcleaner`, window handle present, private 60,571,648 bytes (~57.8 MiB), HandleCount 258; no crash and default fonts fallback. Embedded textures/icons need no files.
- **DPI/multi-monitor**: app and `native.c` do not set DPI awareness or position windows; pkg/ui's `win/shell_win.c` sets Per-Monitor V2 and handles `WM_DPICHANGED`, `AdjustWindowRectExForDpi`, and monitor placement (`MonitorFromWindow`), which the app inherits. I did not independently exercise two physical monitors or a DPI change in this session; no app-specific conflict found.
- **Sample data and machine safety**: search of `app/`, `core/`, `assets/` found no `std.sys.Fs`, registry, network, shell/process, deletion, or telemetry calls. `native.c` only changes its own process affinity/environment, its own window's DWM attributes/icons, reads the animation setting, and waits on a process-local timer; no machine deletion, settings write, or registry touch. Foundations/data are invented constants; the only hidden elevation wording is in the unreachable `Advanced`/`Warn` screens (`SHOW_ADVANCED=false`), with no visible route and no actual elevation.
- **Memory/CPU measurement** (built `app.exe` in scratch, started only that PID, closed only that PID after measuring):
  - Private bytes at 3 s: 62,013,440; after 10 s idle: **61,140,992 bytes = 58.31 MiB** (61.14 million bytes; under 60 MiB binary, slightly over if budget is decimal MB). Working set 61,644,800. HandleCount 237 -> 237.
  - Idle CPU over 10 s: **0.000 ms** (`TotalProcessorTime` 171.875 -> 171.875 ms).
  - Budget: private memory is tight (about 1.7 MiB binary headroom); idle CPU is 0.
- **Size/style**: all `.blood` files are under 300 lines (largest `app/draw.blood` 273, `app/draw_tests.blood` 262; `app/native.c` 133); functions reviewed are under ~50 lines. `app/controls.blood` holds shared controls; no large duplicated implementation. Dead/no-op weight: F2 `.NotDesigned`, and the hidden `Advanced` screen (kept for later, but visible `borrar como administrador` wording should stay unreachable or be gated).
- **Build/tests**: `just check-all` in the worktree at the reviewed commit exited 0: `blood check` ok, `blood lint` 0 findings, `blood test` 42 picked/passed, harness 11 tests OK. Scratch builds/tests used the same Blood 0.0.23 toolchain; no worktree source files were changed during review.

## Evidence still pending

- Add the F1 t0022 regression and confirm the `is_late` mutant fails.
- Fix F2 (no-op links) and F3 (Clean/Done hover/press), and decide F4 waiting contrast/semantics.
- Native icon/timer cleanup (F5) and an actual multi-monitor/high-DPI pass remain pending; F1/F2/F3 keep the verdict FAIL regardless.

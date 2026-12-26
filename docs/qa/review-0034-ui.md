Verdict: FAIL
Reviewed-Commit: bacbf0f9a3fd120a04cd8b803209dc5918fd2d82

# Review 0034: UI corrections, pointer, responsive

Scope: `feat/ui` at `bacbf0f9a3fd120a04cd8b803209dc5918fd2d82`, changes since `068383a`. All
runs were headless (`ui.Scene`/`FakeShell`/`OutlineText`); no window was opened. Scratch work
was under `F:/Trabajo/ezcleaner/.worktrees/_scratch/review-ui-8/`.

## Findings

### F1 (High) - Two different paths can still render identical through the `…(1)…` number

`number_alike` (`app/path.blood:142-163`) assigns numbers only to paths that collide under its
own `look` key, and `in_line` (`:165-167`) inserts the number without verifying the final
strings. A path that literally contains `…(1)…` fits unchanged and is not in the collision
group, while a longer path assigned `…(1)…` can produce exactly the same final string.

Scratch reproduction (`app/review_probe_tests.blood`):

```blood
let a = "C:\\${"p".repeat(50)}1${"p".repeat(50)}\\same.txt"
let c = "C:\\${"p".repeat(50)}2${"p".repeat(50)}\\same.txt"
let fake = app.shorten(a, 46, "…(1)…")
let r = numbered_rows([a, c, fake])
// r.path_in_line(1) and r.path_in_line(3) are equal:
// "C:\ppppppppppppppppppppppppppppp…(1)…\same.txt"
```

`a` and `fake` are different valid paths and both display
`C:\ppppppppppppppppppppppppppppp…(1)…\same.txt` at `room = 46`; the assertion that all rows
are distinct fails. This violates item 2 and can make two rows indistinguishable before a
delete.

### F2 (High) - Look-alike separators and combining marks are still shown raw

`app.visible` (`app/path.blood:27-37`) only escapes the HIDDEN ranges (`:7-12`). Combining
marks and separator look-alikes are not in those ranges:

- `U+2215` division slash: `app.visible("C:\\x\\a\U+2215b")` returns `"C:\x\a∕b"` (not an
  escaped mark). A literal filename containing it can look like a path separator.
- `U+FF3C` fullwidth reverse solidus: `app.visible("C:\\x\\a\U+FF3Cb")` returns
  `"C:\x\a＼b"`, visually a wide backslash.
- `U+0301` combining acute: `app.visible("C:\\x\\a\U+0301b")` returns the raw combining mark,
  which can render as the accented glyph in `C:\x\áb` and impersonate the precomposed path.

These three assertions in the scratch probe all failed with the raw characters shown. Mark
imitation via the `‹`/`›` marker and hidden bidi/C0 controls are closed (see item 1 below);
these visual confusables remain a path-pretending-to-be-another route.

### F3 (High for consent) - At 420x520, selected categories and the Confirm caveat are below the fold with no cue

Scratch probe at 420x520 (the actual `rest` scroll region has no scroll mark; only the
`Files`/`Detail` list draws one):

- **Clean**: selected `category-4` (discord) and `category-5` (miniaturas) have rect bottoms
  below the visible `rest` viewport (`four.y >= room.y + room.h` and `five.y >= room.y + room.h`
  both pass). The footer button uses `State.total_mb`, so it says `borrar 3,4 GB` and counts
  the two invisible selected categories. Nothing on screen says the category list continues.
  This can mislead a user into deleting categories they did not see selected.
- **Confirm**: the `changed` paragraph (`app/draw.blood:148`, "si algo cambió desde el análisis
  o está en uso, queda como está.") extends below the visible rest viewport
  (`changed.y + changed.h > room.y + room.h`) and is cut by the fixed footer without a cue.

Smallest adequate fix: give the shared `rest` scroll region a visible overflow cue when it
overflows (the existing `scroll_mark` used by the Files list can be generalized), and for
Confirm move the `changed` caveat out of `rest` into the non-scrolling `top`/above the footer
so the safety condition is visible without scrolling. Merely adding the scroll cue is the
smallest single change that covers both screens; pinning the Confirm sentence is the small
extra needed for informed consent.

### F4 (Medium) - List cursor goes off-screen when the list shrinks

`App.resize` (`app/look.blood:125-143`) clamps `top_pt` with `Browse.scroll(0, count)` and
updates `shown_h`, but does not call `Browse.reveal` for the cursor. Repro in scratch: on
`showing(.Files)`, resize to 1920x1040, press Down ten times, then resize to 420x520. The
cursor line's bottom is 480pt while the viewport is only 160pt tall (`cur*LINE_H` check
failed with `480 > 160`); the list shows the top rows while the keyboard cursor is below the
fold. The existing fit test only exercises a cursor at the first row. Calling `reveal` after
clamping the scroll (or clamping `top_pt` so the cursor stays in sight) fixes it.

## Item 1 - Review 0029 F1-F5 are closed and pinned by tests

Baseline `blood test app` passed 75/75 before scratch probes; each named test below passes at
the reviewed commit. Scratch mutants were restored after each run.

| Prior finding | Test that pins it | Mutant tried | Result |
|---|---|---|---|
| F1 hidden/bidi controls | `a character that would not be seen is written out` | narrow the `0x2028..0x202F` HIDDEN range to exclude RLO `0x202E` | test fails because the raw RLO byte is not escaped to `‹U+202E›` |
| F2 equal shortened paths | `no two lines of a list read the same at any width` | make `in_line` always use `…` instead of the number | fails at the uniqueness assertion |
| F2 full path is really full | `a full path too long for the panel scrolls and is never shortened` | make `path_lines` use `shorten(..., 20)` | fails showing shortened `C:\f…zzzz...` |
| F3 truthful reason wording | `no reason claims what platform could not find out` | restore old `.Pending` text `windows lo necesita al reiniciar.` | fails its wording assertion |
| F4 wait fallback/release | `without the precise timer the waits still last, and the timer is freed` | remove `wait_plain` fallback; replace `ez_release` body with no-op | fallback fails timing (`200 < 24000000`); release fails `1 != 0` |
| F5 stale Clean note | `the note names a program only while its category is picked` | ignore `picked` in `Report.note` | fails with `edge está abierto...` vs `""` |

Also verified mark imitation (`visible("a‹U+202E›b")` escapes the `‹`) and C0/hidden ranges
in the existing path tests; no new raw control path was found.

## Item 3 - Layout, scales and guard

- Existing `fit_tests` pass: 11 sizes, all nine screens, no text outside its box/margins, no
  overlapping controls, footer/body fit, guard reopens on resize and the same-size resize does
  not reopen it.
- Scratch probe covered the requested 8 sizes (`420x520`, `480x676`, `560x676`, `800x600`,
  `1027x676`, `1280x720`, `1920x1040`, `2560x1400`) for all nine screens at `set_pixel_scale`
  1.0, 1.25, 1.5 and 2.0: `cut_text` empty, `whole(left) == left`, and content width >= 380 in
  every case.
- F4 is the only gap found in this section (cursor visibility after shrink, not cut/overlap).

## Item 4 - 420x520 consent

Reproduced as F3 above. Serious for consent: the Clean button counts hidden selected
categories, and Confirm hides the changed/in-use qualification behind the fixed footer with
no visual cue. Smallest fix stated in F3.

## Item 5 - Pointer loop

Code and tests reviewed: `Motion.wait_ns` returns 0 at rest, `pause`
(`app/motion.blood`) returns `.None` at rest so the runner sleeps in its own message pump;
pointer movement uses `.Frame`/`.Input` bounded by `FRAME_NS` or the guard timer; `a.pointer`
is written from `follow_pointer` each turn and used to detect movement without losing the
last position. `native_tests` verify plain, precise and frame waits; `motion_tests` verify
the pause rules and half-rate hover. No busy loop or lost-position path found. Real window
message timing remains unobservable in headless mode; no finding beyond the code review.

## Item 6 - Native code, handles, seams

`timer` and `icons[2]` are the only native handles added/changed since `068383a`; `ez_release`
closes the timer and destroys both icons, sets them null, and is safe twice; `run` defers
`Native.release` outside `Runner.close` (LIFO closes the window first). `ez_deny_timer` and
`ez_holds_timer` are declared on the private `Native` service in `app/main.blood` but are
called only from `app/native_tests.blood`; no production message, input, path or UI action
reaches them. No other handle leak or production-reachable test seam found.

## Commands and results

- `blood test app` baseline: `listed=0 picked=75 executed=75 passed=75 failed=0 refused=0`.
- Scratch probes for F1-F4/consent/shrink: 3 path probes failed as described; clean/confirm
  fold probes passed; shrink cursor probe failed (`480 > 160`); required sizes/scales probe
  passed.
- Six mutant runs (F1 range, F2 number, F2 full path, F3 wording, F4 fallback, F4 release,
  F5 note) each failed its named test; sources restored after each.
- No real window, pointer action, registry change, or cleanup action was executed.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26. Scratch under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-ui-8/` (deleted after the report).

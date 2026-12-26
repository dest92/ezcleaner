Verdict: FAIL
Reviewed-Commit: fe0164bb1cf3ca52b17290479abe044cbb96453c

# Review 0029: UI lists and review 0022 follow-up

Scope: branch `feat/ui` at `fe0164bb1cf3ca52b17290479abe044cbb96453c`, changes from `1ebade512f9810d08d40a425e4afbd37e2814e90` without the `main` merge: `app/files.blood`, `app/browse.blood`, `app/report.blood`, `app/words.blood`, `app/contract.blood`, `app/sample_report.blood`, `app/draw.blood`, `app/controls.blood`, `app/state.blood`, `app/main.blood`, `app/look.blood`, `app/motion.blood`, `app/native.c`, `app/native_tests.blood` and tests. I also checked `platform/scan.blood` and `docs/architecture.md` where they define the reason meanings the UI words. No window was opened; all runs were headless. Mutants were made only in a scratch copy under `F:/Trabajo/ezcleaner/.worktrees/_scratch/recheck-ui`; the worktree was clean until this report.

## Findings

### F1 (Major) - Undefined control and bidirectional characters are shown raw in paths

Paths are copied unchanged from `Report.path` (`app/report.blood:166-178`) into `app.shorten` (`app/words.blood:89-109`) and into `app.write`/`text_box` (`app/look.blood:138-146`, `app/files.blood:131,141`). There is no escaping or removal of U+202A-U+202E/U+2066-U+2069 bidirectional controls or C0 control characters. I rendered rows with `C:\x\ñ\u{202E}fdp.exe` and `C:\x\line\nbreak\tname\u{0007}.txt` through the headless scene: both draw without a trap, and the text passed to the view still contains the RLO/control code points. DirectWrite/Windows text shaping honors U+202E and other bidi controls, so a filename can render as a different-looking path than the bytes on disk (the usual extension/path spoofing); raw C0 characters also become invisible or layout noise. The preview is the only evidence a user gets before a delete, so paths that can look like another path are a broken preview, not cosmetics. Escape or display controls visibly before `write`; add a headless test with an RLO and a C0 control in a row path.

### F2 (Major) - Middle shortening hides real differences between two paths

`shorten` (`app/words.blood:89-109`) keeps a fixed prefix and suffix and removes the middle. In Blood, this assertion passed:

```blood
let base = "C:\\Users\\<user>\\AppData\\Local\\Temp\\verylongcommonfoldername\\"
assert app.shorten("${base}one\\same.txt", 46) == app.shorten("${base}two\\same.txt", 46)
```

Both different paths render as `C:\Users\<user>\AppData\Local\Temp\very…\same.txt` in the list (`PATH_CHARS=46`, `app/files.blood:6,131`). The full-path panel applies the same lossy `shorten(path, FULL_CHARS * FULL_LINES)` where `FULL_CHARS=63`, `FULL_LINES=18` (`app/files.blood:7,9,139-141`); for paths longer than 1134 characters (for example a 300-character folder plus a 950-character filename with `one`/`two` in the hidden middle), both the list line and the full-path panel become the same shortened string. The comment above `full_path` calls it "The whole path of the current line", and the full-path panel is the only place a long row's distinguishing part can be read. This is a false full-path representation and makes two distinct rows indistinguishable. Keep a distinguishing marker/rank or show the whole path in a scrollable/multi-line control without dropping a middle that can contain the only difference; add a regression with two paths differing only after the kept prefix.

### F3 (Major) - Reason texts make false claims for real reason producers

The UI maps every `core.Reason` to a fixed sentence (`app/words.blood:42-58`) and a tally phrase (`app/words.blood:61-74`). Several are false for cases the architecture explicitly allows and the platform already emits:

- `.Pending` says `"windows lo necesita al reiniciar."` (`app/words.blood:47`) and `"N para el próximo reinicio."` (`:67`). `platform/scan.blood:101-102` emits `.Pending` when the pending restart list itself is unreadable/unlisted (`guards.unlisted`); `platform/scan_tests.blood:221-229` proves that case. Nothing is known to need a restart; the honest message is that the pending list could not be checked (or combined with pending-restart wording).
- `.Active` in the tally says `"N con su programa abierto."` (`app/words.blood:68`). `platform/scan.blood:198-201` emits `.Active` with no `close` when the process list is unreadable (`docs/architecture.md:81` says Active covers an unreadable process list). The single-row text at `app/words.blood:50` says "o no se pudo saber", but the Done tally loses that qualifier and falsely asserts the program is open.
- `.Personal` says `"carpeta personal"`/`"carpetas personales"` (`app/words.blood:54,71`), while `app` must cover a personal or sync folder (`docs/architecture.md:82`; `platform/scan.blood:108-126` emits Personal for sync roots too). A work/shared sync root is not a personal folder.
- `.Denied` in the tally says `"N sin permiso."` (`app/words.blood:72`), while `docs/architecture.md:79` and `core/entry.blood:36` use Denied for a read-only file too; a read-only file has permission and is not "sin permiso".
- `.Io` says `"windows no lo pudo leer."`/`"sin poder leer."` (`app/words.blood:56,73`), while `docs/architecture.md:79` defines Io as any other error. It is accurate for the current scan errors but not for the closed Reason meaning and future clean outcomes.

The texts are short and mostly plain Spanish, but this set is not true for all producers, so the "all core.Reason texts true" requirement fails. Also lowercase product/brand starts (`windows`, `edge`, `ezcleaner`) are a style note; "pedidos" in `Report.summarize` is understandable but not precise. Fix the wording to cover the unreadable/unknown cases and read-only/sync cases, and update the tests that only check distinctness/length (`app/report_tests.blood:72-87`).

### F4 (Medium) - F5 fix code is present but its fallback/release claims are not regression-tested

The F5 fix in `app/native.c:88-103` adds `ez_release` and the fallback `ez_wait_plain` branch. I broke each in scratch and ran the native test:

- Replace the fallback body `ez_wait_plain(ns); return;` with `return;` (`app/native.c:91`): `blood test -k 'both waits'` still passes (`ok ... 1 passed`), because `CreateWaitableTimerExW`/`SetWaitableTimer` succeed on this Windows.
- Replace the whole body of `ez_release` (`app/native.c:96-103`) with a no-op: the same native test still passes.

`app/native_tests.blood:8-22` only measures wait durations and calls `Native.release()` twice without checking that the timer handle or icons were released. There is also no test for `app/main.blood:158-160` ordering (reviewed code is correct: LIFO `defer Native.release` before `defer r.close`, so the window closes first). The current code is not leaking in headless tests, but F5's regression is not protected: add a test seam/counter or a host failure injection for the fallback branch and a release assertion, or document why these cannot be tested headlessly.

### F5 (Minor) - Stale Clean note after a category is deselected

`Report.new` computes `note` once from the first preview skip with `close` (`app/report.blood:47-52,158-164`); `.Pick` (`app/state.blood:113`) changes selection without updating it, and `app/draw.blood:128` always shows it. The sample Edge note is in category Browser; after unticking Browser on Clean, the screen still says `"edge está abierto. se omite hasta que lo cierres."` even though that category is no longer selected. Recompute/filter the note against `state.picked`, or show it only when its category remains picked.

## Review 0022 F1-F5 break checks and other verification

- **F1:** removing `&& is_late` at `core/guard.blood:48` fails the added `regressions.t0022` test at `regressions/t0022_delete_needs_a_fresh_press_tests.blood:75` (exit 1). Fixed.
- **F2:** changing `.ShowFiles` to stay on `.Clean` at `app/state.blood:126` fails `app.keys, wheel, pointer and escape...` at `app/browse_tests.blood:97` (exit 1). Both new links open real `Files`/`Detail` screens; `ShowDetail` opens Detail; back returns correctly.
- **F3:** removing `s.is_guarded() &&` from `touch_of` at `app/main.blood:108` fails `app.the main buttons that do not delete...` at `app/button_tests.blood:122` (exit 1). Clean/Done hover and press feedback now work.
- **F4:** disabling the light face at `app/controls.blood:58` fails `app.the waiting delete button is readable...` at `app/button_tests.blood:107` (exit 1). The waiting button has readable light text, `todavía no disponible` in its accessible name, and the contrast test passes.
- **Lists, 0/1/50,000:** scratch headless scenes drew and navigated a 0-row report, one row with no skips, and one skip with no rows (`h empty report draws and navigates`, `h one row and one skip draw`, passed). Existing `app/browse_tests.blood` frame-cost test (`a frame of 50,000 rows costs the same as one of 100`) and scroll-limit tests pass; `blood test` at the tip reports `picked=163 ... passed=163`. No crash with empty/one/50k virtual rows; 50k memory note is settled and not reopened. Long odd-name drawing including RLO/C0 text also did not trap (F1/F2 are the display defects).
- **Keyboard/focus/scroll:** existing tests pass Tab stops for every screen (Clean minors), warning disabled until ticked, arrow/Page/Home/End key steps, wheel notches and limits, pointer row selection, Escape/volver, focus ring fit inside clipping, accessibility labels and `.Activate`. I added scratch checks for focus after Back: Files→Clean leaves `w.focused() == ui.NO_KEY` and focus not visible (`Detail→Done` likewise no focus ring); the next Tab lands on a visible focus ring. No focus carried to the new screen's delete button—the safety reason for the screen key in `app/draw.blood:20-22` holds. I do not count clearing focus to NO_KEY as a control failure, but it is worth deciding whether a keyboard user should land on Back/list instead.
- **New route/selection check:** reviewed `app/state.blood` and `app/main.blood`; `.Pick` is Clean-only, `.ShowFiles` is Clean-only, `.ShowDetail` is Done-only, `.Files`/`.Detail` allocate `Browse` and only send `.Step`, `.Scroll`, `.Point`, `.Choose`; `Choose` changes `browse.cursor` only, never `state.picked`. Confirm is entered only from Clean with total >0; while on Confirm there are no category controls and `Open`/`Pick` handlers do nothing. All deletes go through `State.can_delete`/`Guard` (`Confirm` and agreed `Warn` only), with a fresh guard opened by the screen transition (`app/state.blood:83-92,144-156`). No new route to a delete without the guard and no selection change after Confirm opened found.
- **Native C review:** memory bounds in `ez_mask` (`app/native.c:49-53`), font path bounds and conversion checks (`:152-167`), `ez_wait_plain` rounding/cap, waitable timer handle lifetime, `ez_render_in_software` process-only affinity/environment, window-only DWM/theme attributes and icon messages, process-local pointer repeat, read-only `SPI_GETCLIENTAREAANIMATION`, and release ordering (`app/main.blood:158-160`, LIFO: `Runner.close` then `Native.release`) were checked. No write outside the process/own window, no global setting/registry/network/delete operation, no unbounded allocation or path overflow found. Missing fonts/textures fall back to defaults/empty image. F4 is the test gap; actual resource cleanup code is correct.
- **Sizes/conventions/dead code:** `.blood` source files are under 300 lines (largest `app/draw.blood` 279, `app/motion.blood` 250, `app/controls.blood` 217); reviewed new functions fit the ~50-line guideline; no new duplicate implementation found. `SHOW_ADVANCED=false` (`app/controls.blood:173-174`) keeps the unreachable v1 Advanced/Warn code and tests; comment says it stays for later; noting, not reopening the approved design. `blood map --smells app` reports expected entry/impl entries and `test_only=21`; public package surface is large but follows the existing app style. No unmarked top-level declarations found. Plain-Spanish wording notes are in F3/F5.

## Commands and environment

- Windows 11 x64, Blood 0.0.23, Python 3.13, headless only (`ui.Scene`/`FakeShell`/`OutlineText`), no window or pointer actions.
- Worktree tip `fe0164bb1cf3ca52b17290479abe044cbb96453c`: `blood check` -> `ok: check`; `blood lint` -> `ok: 0 lint findings`; `blood test` -> `ok listed=0 picked=163 executed=128 passed=163 failed=0 skipped=0 refused=0 cached=35` (exit 0). `just check-all` was not rerun in this review; the three Blood gates cover the changed app package.
- Scratch namespace tests and mutant runs (with `BLOOD_CACHE_DIR=F:/blood-cache`, `heavy.sh`): empty/one/50k/long-name/focus tests as listed; F1-F4 mutants each failed their named test; F5 fallback and release mutants both passed the native test (finding F4). Scratch work will be deleted after the report commit.

## Evidence still pending

- Fix F1 (escape/sanitize bidi and C0 controls), F2 (no lossy indistinguishable middle for list/full panel), F3 (true reason and tally wording for unreadable pending/process lists, sync roots, read-only and other errors).
- Add tests that fail for F1/F2/F3 and for the F5 fallback/release mutants; decide focus destination after Back and update stale `Report.note` (F5 note).

# Window Closing Review (`feat/wire`)

Verdict: PASS
Reviewed-Commit: fd23ea0ef6bc146107680b3543b64a3adeecfaf9

- **Scope:** `app/`, `tools/`, and `docs/` of `feat/wire` at `fd23ea0ef6bc146107680b3543b64a3adeecfaf9`, compared with `f4dc138` (review 0037).
- **Engine parity:** `git diff 8720daf fd23ea0ef6bc146107680b3543b64a3adeecfaf9 -- platform core crash regressions` is **empty** (100% identical to `feat/engine` at `8720daf`).
- **Hard limits observed:** `RELEASED = false` untouched, `LOCKED = true` with `platform.Fence.Shut` in `app/main.blood`, all checks headless with zero desktop windows and zero access to real user folders; exported via `git archive -o` + `tar -xf` to `F:/Trabajo/ezcleaner/.worktrees/_scratch/neon` and removed at end.

## 1. Review 0037 Findings F1–F4 (Probes & One Mutant per Fix)

- **F1 (Done saying `"no se borró nada."` with `.Unknown` rows):** Fixed (`app/report.blood:152` `Tally.is_unsure`, `app/working.blood:53-59`).
  - Probe `z_w2_1`: all-`.Unknown` renders `"SIN CONFIRMAR"`, `"no se sabe cuánto se borró."`, and the unknown count; never renders `"no se borró nada"`, `"0 bytes"`, or `"borrados."`.
  - Mutant `M01_F1_unknown_unsure` (`app/report.blood:152`, drop `+ t.unknown`): **KILLED** (`app/truth_tests.blood:17`).
- **F2 (Done presenting `.Requested` as removed / freed space):** Fixed (`app/report.blood:142-163, 260-269`, `app/words.blood:88-100`, `app/working.blood:53-68`).
  - Probe `z_w2_1`: all-`.Requested` renders `"SIN CONFIRMAR"` + `"se pidió borrar ... falta confirmarlo."` (never `"borrados."` or `"0 bytes"`). Mixed `10 KB` `.Removed` + `500 MB` `.Requested` + `.Unknown` + `.Skipped` + `.Unattempted` shows **only** `10 KB` as `"borrados."`, keeps `500 MB` separate under `"se pidió borrar ... falta confirmarlo."`, marks Detail row `"pedido"` with `"sin confirmar que se borró."` (`is_doubtful = true`), and formats Detail summary `"1 borrado, 10 KB. 1 pedido sin confirmar, 500 MB. ..."`. Empty-dir-only `.Removed` (`2` dirs, `0` bytes) + `200 MB` `.Requested` shows `"2 archivos"` `"borrados."`, never `200 MB`.
  - Mutants `M02_F2_requested_counts_removed` (`app/report.blood:159`) and `M03_F2_done_headline_requested` (`app/working.blood:56`): both **KILLED** (`app/truth_tests.blood:30, 58`).
- **F3 (Clean note and Done `why` cut at 6 lines at 420 px):** Fixed (`PARAGRAPH_LINES` removed; `app/look.blood:118-132` `wrapped` wraps all lines and falls back to `app.cut` for oversized words; `rest` scrolls with `↓` cue).
  - Probe `z_w2_2`: combined Clean note (`Past { unknown: 500_000, gap: true }` + `VisualStudio` active owner + `TEMP_IS_NEW`) at `420x520` renders every word including `"no se toca."` and `PAST_GAP`.
  - Mutants `M04_F3_six_line_cap` (`app/look.blood:121`, restore `< 6`) and `M05_F3_long_word_not_cut` (`app/look.blood:125`): both **KILLED** (`app/truth_tests.blood:112, 119`).
- **F4 (500,000 rows freezing UI thread in `fit_paths`):** Fixed (`Report.fit_paths` removed; `App.prepare` and `App.resize` touch no paths; `app/files.blood:51` calls `app.tell_apart` only for visible rows `[first..end)`).
  - Headless benchmark probe `z_w2_5` at `560x676` (and resizes to `800x676`, `420x520`):

| Rows | Build fixture | `Report.new` | Open list (`ShowFiles`) | 2x `resize` | `draw` |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 50,000 | 16 ms | 1 ms | 1 ms | 0 ms | 1 ms |
| 500,000 | 166 ms | 9 ms | 11 ms | 0 ms | 0 ms |

  - Down from 2,599 ms at 500k rows in review 0037 to 11 ms open / 0 ms resize / 0 ms draw (no freeze, no trap, no OOM; memory above 60 MB at 500k rows is the known note).
  - Mutant `M06_F4_tell_apart_disabled` (`app/path.blood:146`): **KILLED** (`app/path_tests.blood:51`).

## 2. New Features Since Review 0037

- **`.Removed` vs `.Requested`:** Separated everywhere — `Tally.removed` vs `Tally.requested`, Done headline & freed bytes, Done body paragraphs, Detail summary (`tally_text`), and Detail row labels (`"borrado"` vs `"pedido"` + `is_doubtful = true`).
- **Progress from `go(done)`:** `Wire.go(done)` stores `p.rows = done`; `working.blood:22` renders `"${a.pace.rows} de ${app.files_text(a.state.total().files)}."`, switching immediately to `"cancelando: lo que falta queda como está."` when `.Cancel` sets `is_ending`. Probe `z_w2_4` verified exact sequence `[0, 1, 2, 3, 4]` across `.Removed`, `.Skipped(.Busy)`, `.Requested`, and `.Unattempted` on partial category selection (denominator `5`, not `8`).
- **Skipped entries stored by folder (`app/skips.blood`):** Verified in `z_w2_3` across shared folders, interleaved `.None` whole-category skips, UTF-8 multibyte filenames (`café_日本語.tmp`), slashless names, trailing slashes, empty paths, and partial `Report.renew` (new skips replace only scanned categories; unticked categories keep exact `category`, `reason`, `close`, and `path`).
- **Gap text (`app/words.blood:128`):** `PAST_GAP = "el registro de limpiezas está incompleto: si falta alguna, no se sabe qué borró."` — true both for an interrupted first start (where no clean happened) and for a damaged journal after a clean.

## 3. Consent Timing Re-Check

Verified in `z_w2_4` alongside existing `worker_tests` / `work_tests` / `stack_tests`:
- `.Pick` ignored during `.Scan { asks: true }` and `.Confirm`.
- Rapid double press before 500 ms guard wait refused; window resize on `.Confirm` restarts the 500 ms wait; rapid follow-up strike within 500 ms of a refused strike also refused; fresh strike >= 500 ms succeeds.
- `.Cancel` on Scan 2 after `.Scanned(ticket)` already arrived voids the ticket (`.Void` queued) and returns to `.Clean` without entering `.Confirm`.
- `.Back` from `.Confirm` voids the ticket (`.Void` queued) and blocks subsequent `.Clean`.
- Partial category selection scans, shows, counts in progress, and tallies only the ticked categories.

## 4. Gates & Narrowest Capabilities

- `app/package.blood` declares `caps: [.Fs, .Clock, .Random, .Scheduler]` (minimum required by `platform`'s `[.Fs, .Clock, .Random]` plus `PoolTasks` `.Scheduler` for the worker).
- `tools/gates.blood:198` allows only those four caps for `app` (refusing `.Env`, `.Net`, `.Process`, `.Stdio`).
- `tools/gateway.blood:243` + `tools/allowlist.blood:79` restrict `"main"` (`std.sys.Clock`, `std.sys.Random`) exclusively to `app/main.blood`, while all other product files in `app/` fall through to `"prod"` (`pkg == "platform"` -> zero `std.sys.*` allowed).
- **Live `ezt.exe` refusal probes:**
  - `G1_app_main_std_sys_Fs` (`std.sys.Fs` in `app/main.blood`): **REFUSED** (`rc=1`, `'std.sys.Fs' not allowed; extend the 'main' row`).
  - `G2_app_worker_std_sys_Fs` (`std.sys.Fs` in `app/worker.blood`): **REFUSED** (`rc=1`, `'std.sys.Fs' not allowed; extend the 'prod' row`).
  - `G3_app_worker_std_sys_Clock` (`std.sys.Clock` in `app/worker.blood`): **REFUSED** (`rc=1`, `'std.sys.Clock' not allowed; extend the 'prod' row`).
  - `G4_app_pkg_extra_Env` (`.Env` in `app/package.blood`): **REFUSED** (`rc=1`, `disallowed cap '.Env'`).

## 5. `just check-all` and 13 Mutants

- **`just check-all` on clean export of `fd23ea0ef6bc146107680b3543b64a3adeecfaf9`:** exit 0 (`blood check` ok; `blood lint` exit 0 with 2 pre-existing `advice` items in `tools`; `formal/gate` 4/4 passed; all 10 `ezt` gates `OK`; `blood test` **383/383 passed**).
- **13 mutants in changed lines (run against commit's own test suite only): 13 KILLED, 0 SURVIVED.**
  - `M01_F1_unknown_unsure` (`app/report.blood:152`): **KILLED** (`app/truth_tests.blood:17`)
  - `M02_F2_requested_counts_removed` (`app/report.blood:159`): **KILLED** (`app/truth_tests.blood:30`)
  - `M03_F2_done_headline_requested` (`app/working.blood:56`): **KILLED** (`app/truth_tests.blood:58`)
  - `M04_F3_six_line_cap` (`app/look.blood:121`): **KILLED** (`app/truth_tests.blood:112`)
  - `M05_F3_long_word_not_cut` (`app/look.blood:125`): **KILLED** (`app/truth_tests.blood:119`)
  - `M06_F4_tell_apart_disabled` (`app/path.blood:146`): **KILLED** (`app/path_tests.blood:51`)
  - `M07_go_done_ignores_arg` (`app/worker.blood:107`): **KILLED** (`app/worker_tests.blood:124`)
  - `M08_cleaning_hides_pace_rows` (`app/working.blood:22`): **KILLED** (`app/truth_tests.blood:41`)
  - `M09_skips_path_from_zero` (`app/skips.blood:39`): **KILLED** (`app/report_tests.blood:148`)
  - `M10_skips_keep_inverted` (`app/skips.blood:32`): **KILLED** (`app/report_tests.blood:148`)
  - `M11_gap_text_old_claim` (`app/words.blood:128`): **KILLED** (`app/stack_tests.blood`)
  - `M12_gateway_main_row_all_app` (`tools/gateway.blood:243`): **KILLED** (`tools/gateway_tests.blood`)
  - `M13_gates_app_allows_env` (`tools/gates.blood:198`): **KILLED** (`tools/gates_tests.blood`)

## 6. Non-Blocking Notes

1. **Memory above 60 MB at 500,000 rows:** Known and waiting on the user; 50,000 rows stays within budget, and `app/skips.blood` now deduplicates skip folders.
2. **Oversized word in `app/look.blood:124-126`:** When `wrap_at` hits a word longer than `room`, `wrapped` calls `app.cut(rest, room)` on the entire remaining string and breaks, so words following an oversized word are cut at `room` chars rather than word-wrapped. Zero characters are lost and normal Spanish prose has no words longer than `room`.
3. **Empty-dir singular phrasing (`app/working.blood:59`, `app/words.blood:158`):** If exactly `1` empty directory (0 bytes) is `.Removed`, the headline shows `"1 archivo"` followed by plural `"borrados."` — minor cosmetic grammar only.

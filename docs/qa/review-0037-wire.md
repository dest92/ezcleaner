Verdict: FAIL
Reviewed-Commit: f4dc138032be22e854ea43d6ece2cc176e2a2a89

# Review 0037: the window on the real scan and the locked engine

Scope: `feat/wire` at `f4dc138032be22e854ea43d6ece2cc176e2a2a89`. Reviewed `app/` and
`docs/` changes against `main` and the approved engine baseline
`5a656abcdcdab8458486d54275ce0848c1d039ff` (review 0036). All runs were headless; no window was
opened and no real clean was run. One real read-only scan was taken, totals only. Scratch work
was under `F:/Trabajo/ezcleaner/.worktrees/_scratch/review-wire/`.

## Findings

### F1 (High) - Done says "no se borró nada." while unknown outcomes exist

`app/draw.blood:257-267` chooses the title text only from `t.requested.files`:

```blood
app.write(mut v, "what", if t.requested.files == 0 { "no se borró nada." } else { "borrados." }, ...)
...
if t.unknown > 0 { app.paragraph(mut v, "doubt", "${t.unknown} sin confirmar: no se sabe si se borraron.", ...) }
```

When every outcome is `.Unknown`, `t.requested.files == 0`, so Done renders both
`no se borró nada.` and `N sin confirmar: no se sabe si se borraron.` That is a false claim:
an unknown outcome explicitly means it is not known whether files were removed. Scratch probe
`review probe done unknown says nothing false` failed at
`review_probe_tests.blood:77` (`assert !all.contains("no se borró nada.")`).

The headline must not say nothing was removed when `t.unknown > 0`; it should use a neutral
result such as `0 pedidos.` or `no confirmado.` and leave the unknown count as the result.

### F2 (High) - Done presents `Outcome.Requested` as removed and as a freed-size delivery

`app/report.blood:162` accumulates `t.requested` from `.Requested`, and
`app/draw.blood:257-259` shows that amount followed by `borrados.`. The engine contract says the
opposite: `platform/cleaner.blood:23` states "`Requested` is not a claim that space was freed",
and `docs/safety.md:78` says "Report each row as requested, skipped with a reason, unknown or
unattempted. Never claim freed space from a request."

Scratch probe `review probe done requested does not claim removed` failed at
`review_probe_tests.blood:87` (`assert !all.contains("borrados.")`) with `sample_done()`.
The row labels already say `pedido` (`app/report.blood:257`), but the main Done headline still
claims the requested bytes were deleted. The locked build avoids this only because every row
becomes `.Skipped(.Denied)`; the app's own unlocked UI path and interface still violate the
truth contract. Use `pedidos`/`solicitados` (not `borrados.`) and do not present requested bytes
as freed space.

### F3 (Medium) - The Clean note is cut at six lines; the Temp-zero sentence disappears at 420 px

`app/look.blood:118,133-141` renders at most `PARAGRAPH_LINES = 6` lines and silently discards
the rest. `Report.note` (`app/report.blood:195-206`) joins the earlier-unknown text, an open
program reason and `TEMP_IS_NEW`; at the minimum window width the joined text can exceed six
lines. Probe `review probe combined note is never cut` constructed
`Past { unknown: 500000, gap: true }`, an open program and a recent Temp skip with an empty
found set at 420x520. `report.note(ALL)` contains `no se toca.`, but the rendered scene does not
(assertion failed at `review_probe_tests.blood:133`); the rendered lines end at `lo de menos de
7 días`, dropping the rest of the required sentence.

The same cap affects `t.why` on Done at 420 px: with all ten skip reasons the joined text needs
about eight lines and the last reasons are dropped. The paragraph must not discard text (or the
screen must split/scroll the note; the Clean/Done rest area already supports scrolling).

### F4 (Medium) - 500,000 rows block the UI thread for several seconds

Measured in a scratch headless scene at 560x676 with synthetic rows using `std.perf` and live
clock:

| rows | build rows | Report.new | arrange | fit_paths | draw | total | heap bytes | peak RSS |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 50,000 | 12 ms | 0 ms | 2 ms | 247 ms | 6 ms | 268 ms | 37,360,280 | 33,312,768 |
| 500,000 | 120 ms | 7 ms | 19 ms | 2,599 ms | 50 ms | 2,797 ms | 286,705,720 | 244,789,248 |

No OOM or trap occurred, but `Report.fit_paths` (`app/report.blood:121-125`) runs synchronously
on the UI thread every time `App.prepare` opens a list or `.Done` (`app/app.blood:165-169`) and
on every size change while a list is visible (`app/app.blood:192`). At 500,000 rows opening the
list or changing the window size freezes the window for roughly 2.6 s; opening Detail or
finishing into Done repeats that work. At 50,000 rows the same operation is 247 ms.

Memory note (known): 50,000 rows is within the 60 MB budget (`heap_bytes` 37.4 MB, peak RSS
33.3 MB); 500,000 rows reaches 286.7 MB heap and 244.8 MB peak RSS. Cheapest improvements:
(1) do not call `fit_paths` for `.Done` in `App.prepare` — Done only needs `arrange` for its
tally (Detail will fit paths when opened); (2) skip the `fit_paths` call in `App.resize` when
`fit.path_chars() == report.room`; (3) in `Report.fit_paths`/`number_alike`, compute hashes from
the report lines without materializing a cloned `paths: Vec<str>` (the current copy accounts
for a large part of the peak); a truly smooth 500,000-row list needs path numbering off the UI
thread or cached.

## Item checks

### 1. Consent

- Ticked categories are fixed during the second scan: `State.apply .Pick` only accepts
  `.Clean` (`app/state.blood:182`), and the scan screen draws no switch controls. Probe
  `review probe tick during second scan and ticket rows` passed: after `AskClean`, `.Pick`
  calls during the scan left `state.picked` unchanged, the scan only produced rows for the
  ticked categories, the ticket rows were a prefix of `preview.rows`, and the clean tally
  covered exactly that many rows.
- Double press, repeated `AskClean`/`Clean`, and one call at a time are covered by
  `app/worker_tests.blood` (`a slow scan...`) and passed.
- A result that arrives after cancel is discarded: probe `review probe cancel second scan
  after result ready` passed (`Scanned` with a ticket after `.Cancel` leaves `Clean`, no
  ticket, and queues `.Void`). Existing work tests cover both scan directions.
- Expiry: engine regression `t0040` (in the full suite) tests 899,999/900,000 ms exactly and
  backwards ticks; app probe `review probe expired ticket reaches halt` passed, reaching
  `Halt(.Ticket)` with no clean.
- Second copy: `app/stack_tests.blood` runs two workers in a TempDir; the second reaches
  `Halt(.Running)`, the first still holds the journal, and retry works after close; passed.
- No rows are cleaned from a dismissed confirmation: `App.void` runs on `Confirm -> Clean`
  (`app/app.blood:43,83-87`) and the ticket is consumed before the clean order.

### 2. Truth

- F1-F3 above are the truth gaps found by new probes.
- Existing tests cover every `Reason` text, `kept_text`, every `Stop` title/sentence, `Halt`
  sentences and outcome rows; `just check-all` passed them all. All outcome rows distinguish
  requested, skipped (with reason), unknown and unattempted; requested rows say `pedido`, not
  removed. The Done headline issues are F1/F2 and the note cutoff is F3.
- Real read-only scan (one allowed): `681` rows, `7,709` skips; category totals included
  `/Temp` = `0` rows, `0` bytes; `past_unknown=0`, `past_gap=false`. No paths or names were
  printed. The app stack completed with real `Folders`/`Disk`/`Machine` and a TempDir journal
  store, without error.
- The Temp-zero lease in normal cases (`TEMP_IS_NEW`) and the shader warning `una sola vez.`
  before confirmation are present; NuGet is off by default (`State.new` uses
  `on_by_default`, `core` tests and `state_tests` pass). Combined-note truncation is F3.
- Earlier unknown results: `Report.note` and preview summary include `past_text`; resets
  produce `gap=true` through the engine and a new scan replaces the old past. A minor wording
  note: `stopped_text(.Clock)` says "cambió la hora" while `Engine` can also fail that stop
  when a clock sample cannot be read (`Halt.Clock` says both). `Halt.Ticket` says the analysis
  "vale 15 minutos..." even in the rare case `Cleaner.scan` returns no ticket because random
  bytes are unavailable, not because it expired. These are rare wording notes, not the
  verdict.

### 3. Threads

- One worker thread: `main.main` forks `app.serve(wire)` (`app/main.blood:215-220`) and the UI
  thread only touches `Wire` channels/atomic/mutex. `Wire.next` blocks on the channel (no busy
  wait); the UI polls progress only while busy at `WATCH_NS = 100 ms` (`app/main.blood:26`).
- Cancel and close: `worker_tests` cancel a scan at each directory, cancel a clean at each row,
  close at several moments during scan and clean, and check `now == 0`, `most == 1`, no
  leftover worker; all passed. Closing sets `stop`, closes `orders`, joins the worker before
  `Wire.release`; `app.work` keeps `Cleaner.Live` open through the provide scope and returns
  only after the orders channel closes, so no engine call occurs after its layer closes.
- No trap, deadlock or leaked thread/handle was found in the tested paths; `Store.Win`,
  `Cleaner.Live`, `ui` runner and native timer/icon releases are scoped and joined. The
  existing `app/stack_tests` second-copy and startup paths passed.

### 4. Composition and startup

- `app/main.blood:200-208` checks `Machine.elevated()` (line 202) before `platform.roots()`
  (line 205), and provides exactly `platform.Store.Win(home), platform.Fence.Shut,
  platform.Engine.Win, platform.Cleaner.Live` (line 207). `platform.Native` is absent;
  `LOCKED` is `true`, and the source test pinning the Fence string passes.
- Startup probe `review probe opening creates only the journal` passed in a TempDir: after
  opening and the initial scan the only created file was
  `AppData/Local/ezcleaner/journal`, exactly `JOURNAL_BYTES`; no other files under `Local` or
  the profile. Probe `review probe missing LocalAppData is a start error without files` passed:
  missing Local maps to `Halt(.Store)` and creates nothing. Existing elevated stack test leaves
  no journal behind. `just check-all` passed.

### 5. Many rows

See F4 and the measurement table. 50,000 rows fit the 60 MB target; 500,000 rows do not fit the
memory target but are within the known memory note; the 2.6 s synchronous path rework is the
freeze risk.

### 6. Conventions, dead code, tests

- `blood check`, `blood lint` (`0 lint findings`) and all gates pass; max `app` file is 295
  lines (`app/work_tests.blood`) and `app/draw.blood` is 293; no public `app` function was
  found referenced only at its definition. Tests are headless and cover the stated behaviors;
  the main gaps found are the truth cases F1-F3 not covered by existing tests.

## Commands and results

- `sh _briefs/heavy.sh just check-all` on the real `wire` worktree: `blood check` ok;
  `blood lint` 0 findings; `blood test` `picked=327 executed=286 passed=327 failed=0`;
  `python scripts/tests/test_integrate.py` 11 tests `OK`.
- Scratch baseline `blood test app`: `passed=104 failed=0`.
- Scratch probes: four consent/truth/startup probes passed (`review probe tick during second
  scan and ticket rows`, `review probe cancel second scan after result ready`,
  `review probe expired ticket reaches halt`, `review probe opening creates only the journal`,
  `review probe missing LocalAppData is a start error without files`); the two Done truth
  probes and the combined-note probe failed as described in F1-F3.
- One real read-only scan: rows/skips totals above; no clean was executed.
- Stress probes at 560x676 produced the F4 table; no OOM or trap.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26.

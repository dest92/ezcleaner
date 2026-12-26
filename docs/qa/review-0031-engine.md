Verdict: FAIL
Reviewed-Commit: b4c7a04a869e4451bdafa7a8bedd0e59ebc277da

# Engine review A: 2026-12-26, moved target b4c7a04

Scope: export of `feat/engine` at `b4c7a04a869e4451bdafa7a8bedd0e59ebc277da` (changes from `6938716e34ed4a9885c52a0bec67b149730d7990` in `core/names.blood`, `platform/journal.blood`, `platform/cleaner.blood`, `platform/store.blood`, `platform/gate_tests.blood`, docs, tests `t0049`-`t0061`, `crash/clean.blood`, `platform/stream_tests.blood`). Review was done on the export at `F:/Trabajo/ezcleaner/.worktrees/_scratch/reviewer`, never in the engine worktree. No real clean, no elevation, no SUBST, no registry writes, no window. All deletions in tests were only inside TempDirs/Yards created by the tests.

## Closed / changed by b4c7a04

- The earlier finding that `Store.Win.hold` created `ezcleaner` through a junction above `local` is closed for the initial junction check: `pin_local` now verifies `local` before `make_dir` and `t0058` passes with junction parents. Residual TOCTOU is F4 below.
- The earlier reset-of-short-file finding is closed by the redesign: blank/short reservation files are refused without writes (`t0055`: "a reservation that never finished has nothing to empty"), and a short nonblank file is now intentionally reset and extended (`t0055`: "a short or foreign file ends as a whole journal with a gap"), with the flushed Reset record ordered before clearing. The reset boundary defect remains F3.
- The new `claim`/busy guard, repeated-category `once`, cancel-during-scan handling, `pin_local`, superscript device names, and FULL-ring gap tests were exercised; all 202 intended tests at the tip pass (see Commands).

## Findings

### F1 (Major) - C1 Unicode control characters still pass `core.name_ok`

`core/names.blood:11-14` checks UTF-8 **bytes**: `c < ' '`, `0x7F`, separators, wildcards and trailing dot/space. U+0080-U+009F (C1 controls, Unicode category Cc) encode as `C2 80`-`C2 9F`; every byte is above space, so `name_ok` returns true. The same predicate is used by `core.judge`, `roots.drive_path`, and `pending_target` (`machine.blood:48`).

Evidence run: a temporary test in the export asserted `!core.name_ok("a\u{85}")` and `!core.name_ok("a\u{9f}")`; it failed at line 19 (`assert !core.name_ok("a\u{85}")`). Threshold: U+0085 as UTF-8 `C2 85`, not a reserved byte in the current loop.

Failure scenario: an existing NTFS file whose name contains U+0085 or another C1 control is listed, judged eligible, counted in totals and can be offered and deleted; a pending-restart component containing it is treated as a `.Literal` instead of `.Doubtful`. This violates rule 5/S04 ("control character") and lets invisible/control bytes into the preview path. Fix: check Unicode scalar values/control categories (at least all C0/C1 controls and DEL; `std.unicode` or explicit `C2 80..9F` rejection), and add the C1 cases to `core_tests.blood`.

### F2 (Major) - An elevated app can return a Personal-skipped Preview when roots cannot be verified

`platform/cleaner.blood:127-137` (`survey`) evaluates `roots()?` as an argument to `scan` inside its `try`. `roots()` runs before entering `scan`, so `refuse_elevated()` in `platform/scan.blood:59-62` is never reached when a personal/known folder is missing or unverifiable. The `NoFolder` arm at `cleaner.blood:130-133` instead builds a report with one `.Personal` skip per requested category; `Cleaner.scan` then returns a Preview with no ticket. Direct `job.work` maps the same failure to `.Failed`.

Evidence run: temporary test `zzreview elevated with unverifiable folders reports Elevated` (elevated `Machine.Hand`, a `Folders` layer failing `NoFolder` for every folder, `Cleaner.Live`) asserted `Cleaner.scan` fails `Stop.Elevated`; it failed at line 39 because the call returned a Preview (`Option` of `Stop` was `.None`), not `Elevated`.

Failure scenario: the signed-in token is elevated and one personal folder cannot be determined (for example, its known-folder lookup fails). S01 says elevation stops with its reason, and the app must say why; instead it reports an ordinary personal-skip preview. No rows are deleted in this path, but the stopped condition and its reason are wrong. Fix: perform `refuse_elevated()` before any `roots()` lookup (move `roots()` inside `scan`, or call `refuse_elevated()` at the top of `survey`/`job.work` before resolving folders), and add the elevated+NoFolder eval.

### F3 (Major) - Reset succeeds but leaves a damaged journal for a valid record in the top sequence window

`platform/journal.blood:30,133,188-195`: `LAST_SEQ = std.u64.MAX / 2`; `judge` rejects only `seq > LAST_SEQ`; `reset_journal` computes `above = (x.seq / SLOTS + 1) * SLOTS` for each valid record with `x.seq <= LAST_SEQ`. For any valid record with `seq >= LAST_SEQ - 8191` (the last 8,192 sequence values at or below `LAST_SEQ`), the next ring boundary is `2^63 = LAST_SEQ + 1`. The reset record is written with `seq = above > LAST_SEQ`; `reset_journal` returns success, but the next `journal()`/`judge` rejects its own reset record (`if seq > LAST_SEQ`) and the journal is still damaged. At the exact top, `judge` accepts a record with `seq == LAST_SEQ`, while `Journal.begin` then allocates `next = LAST_SEQ + 1`, producing records the same `judge` rejects.

Evidence run: temporary test `zzreview reset of a record at LAST_SEQ leaves a readable gap` wrote a checksum-valid Intent at slot 8191 with `seq = std.u64.MAX / 2`, called `reset_journal` through `Store.Memory`: line 49 (`reset_journal` returned success) passed; line 51 (`assert after is .Some`) failed because `journal()` after reset returned `Lost`. The same range includes `LAST_SEQ - 1` through `LAST_SEQ - 8191`; `t0061` tests only `LAST_SEQ + 2` and `LAST_SEQ - 8192` plus `LAST_SEQ - 1000`, so it misses the boundary.

Failure scenario: a damaged journal containing a valid record near the top of the allowed sequence range is offered for reset; the user confirms; `Engine.reset` reports success but the journal remains refused on the next scan/start, so the previous unknown is not reported and the app cannot proceed until another reset. Fix: reserve the sequence window consistently (reject `seq >= LAST_SEQ - SLOTS + 1` as damage, or make `LAST_SEQ` a safe multiple of `SLOTS` and fail/reset-to-zero when `above > LAST_SEQ`), and add evals for `LAST_SEQ`, `LAST_SEQ - 1`, and `LAST_SEQ - 8191` in `t0061`/`t0055`.

### F4 (Major) - Journal folder is checked, closed, then opened by path; a child swap can create the journal on the far side of a junction

`platform/store.blood:69-90`: `hold` pins and verifies only `local` (`pin_local` at lines 95-106), calls `make_dir` for `local\\ezcleaner`, calls `direct(dir)` (line 77), then opens `local\\ezcleaner\\journal` by path with `JournalApi.open` (line 81). `direct` (lines 110-117) opens `ezcleaner`, verifies it, and closes its handle on return (`defer close_handle(h)`) before returning a bool. `FILE_FLAG_OPEN_REPARSE_POINT` on `JournalApi.open` protects only the final `journal` component, not the intermediate `ezcleaner` directory. Holding `local` does pin `local` and its ancestors, but not its child `ezcleaner`.

Evidence run: a read-only OS probe (in the scratch path only, no engine deletion) opened `local` with the same `LIST_ACCESS`, share `3`, `OPEN_FLAGS` as `pin_local`, then attempted `os.rename(local/ezcleaner, local/ezcleaner-away)`: the rename succeeded despite the held `local` handle (renaming `local` itself or an ancestor failed with access denied). Code inspection confirms `direct` has already closed its `ezcleaner` handle before `JournalApi.open` executes.

Failure scenario: another process renames `ezcleaner` and puts a junction there in the window between `direct` and `JournalApi.open`; `OPEN_ALWAYS` follows the intermediate junction and creates `local\\ezcleaner\\journal` (or opens a far-side file) before `ours` rejects `real_path(h) != path`. This violates the new safety text at `docs/safety.md:82` ("The folder `ezcleaner` is created only while `L` is held open, after verifying that it is an ordinary directory reached without links") and can leave a new `journal` outside the verified LocalAppData tree; if the far side has a journal file, opening it without sharing can also disturb it. The existing `t0058` only tests pre-existing junctions, not a swap after `direct`. Smallest fix: have `direct` return the open `ezcleaner` handle (share read/write, no delete), retain it through `JournalApi.open` and `ours`, and create/open the journal relative to that handle (or use a handle-relative `NtCreateFile` OPEN_IF); add a deterministic seam/race test that swaps `ezcleaner` after `direct`.

### F5 (Major) - The full-ring torn-write exception hides real corruption and bypasses the no-Start check in a non-full ring

`platform/journal.blood:145-151` (`ahead_torn`) returns true when any of the next `BATCH` ring slots is nonblank and fails to decode; because the ring modulo is `SLOTS`, those are exactly the oldest `BATCH` slots relative to `last`. `look_back` at lines 154-166 then treats **any** bad slot with `d >= SLOTS - BATCH` as `started = true; break`, with no check that the ring actually wrapped/filled or that the bad record is from a torn write. This also bypasses the explicit check at line 181 (`if !started && last < SLOTS { fail Lost }`).

Evidence run: temporary test `zzreview corrupt start in a near-full ring is lost` built a valid journal through the real `Journal` API: Start seq 0, 63 batches of 64 rows, then one batch of 43 rows, so the newest sequence is 8150 with 8,151 records in the 8,192-slot ring (not full). It changed byte 0 of slot 0 (the Start record) to 9 and called `journal()`. The expected damaged result (`None`) failed at line 75; `ahead_torn` saw the corrupt slot 0 as one of the next 64 slots from 8150, and `look_back` hit it at `d = 8150 >= 8128`, set `started = true`, and returned a `Journal` with a gap instead of `Lost`. The same exception hides corruption of any old record in the oldest 64 slots of a genuinely full ring if it is not the torn next write. `t0059` covers the intended full-ring cut; `t0042` only damages below the threshold with `last` far below `SLOTS`.

Failure scenario: a damaged old record or Start in the oldest batch region is reported as a torn last record; `Engine.past` returns a `Past` gap and the app may proceed/start a new journal instead of treating the journal as lost or offering a reset. For a journal that never reached capacity, a missing Start is accepted solely because an old slot in the next-write window is nonblank. Fix: gate the exception on actual full-ring occupancy (at least `last >= SLOTS - 1`, and preserve the `t0059` cut cases) and distinguish the torn next-write slots from corrupted old records where possible; add evals for corrupt old records and Start in a near-full ring.

### F6 (Major, structural; not executed) - `DeleteApi` and `hold_at` are public extern calls; the lock is only enforced inside private callers

`platform/delete.blood:8-14` exports `pub shareable extern service DeleteApi { fn hold_at(...); fn dispose(...); }` while `RELEASED: bool = false` and `erase`'s `permitted`/`core.allow` checks live only in private `erase` (lines 51-60). Any package that can provide the platform FFI services (for example the existing `regressions.run.Native` bundle, or a future package with `allow_ffi: true` for `platform`) can open a handle for `DELETE` with `CreateFileW`/`Kernel32.create_file` and call `DeleteApi.dispose(handle, 4, [1u8], 1)` directly; `DeleteApi.hold_at` similarly opens deletion-capable handles without asking `Fence`. The `gate_tests.blood` checks are source-text tripwires, not a runtime guard. I did not execute a raw `dispose` outside a Yard because the review limits forbid it; the exposure is confirmed by the declaration and call graph.

Failure scenario: a future non-test app or helper granted platform FFI accidentally calls the raw service (or reuses a helper bundle); it deletes without the one `erase` lock/yard/facts gate, bypassing `RELEASED = false`. Smallest fix: make `DeleteApi` (and the raw `hold_at`/`dispose` entrypoints) non-public outside `platform`, and have tests use a platform-owned guarded fixture; keep all runtime-disposition calls behind one service operation that checks `permitted` and `core.allow`.

## Study of the moved-target extra-care points

- **Reset order**: `reset_journal` writes only the 128-byte Reset record, flushes, then rewrites the full 1 MiB with the same first record and flushes. The first record is durable before rest; a cut anywhere leaves damaged or reset, no old result (`t0055` repeated cuts and `t0054` random cuts passed in the suite). The sequence-boundary defect F3 remains.
- **Nested calls / busy flag**: `claim`/`defer yield_desk` releases after structured failures and after cancel (`t0056` passes). A Blood trap skips `defer` (`defer runs on structured exits, not traps`); if a trapping callback can be caught by the host, `Desk.busy` stays true for that layer. Native traps abort the process, so no safe continuation exists in production; note for tests/future catchable traps. `claim` also writes `d.busy = true` even when `free` is false; it is harmless today because the outer call owns the release, but should be `if free { d.busy = true }`.
- **Full-ring torn excuse**: see F5; it can hide old damage and bypass `last < SLOTS` Start requirement.
- **Held parent**: `pin_local` correctly rejects initial junctions and holds `local`/ancestors against rename (OS probe: ancestor/parent renames denied), but `ezcleaner` itself is not held across the later path open; see F4.
- **Gate relaxation**: `opening == files + 3` now counts the third `Kernel32.create_file` in `store.pin_local`; the exact line assertion in `gate_tests.blood:102-103` pins its `LIST_ACCESS`, share 3, `OPEN_EXISTING`, `OPEN_FLAGS`. The count is still a text tripwire (a swap of two call sites keeps the count), not a proof; no gate-test failure found.

## Other notes (not blocking by themselves)

- **`Disk.open_dir` does not compare the opened directory with the listing entry's ID** (`platform/disk.blood:46-53`); `open_listed` for root components does (lines 87-93). A directory swapped under a listed name during a scan can be walked and produce rows whose `seen.id` is from the replacement while their parent place ID is from the old listing; `run`'s `pin`/`verify` normally catches the mismatch before deletion, but the preview/evidence can still read a directory other than the one listed. Pass the `Entry`/ID into `open_dir` and compare identity as `open_listed` does.
- **`Cleaner.damaged` maps `Engine.past` failures other than `Stop.Journal` to `Stop.Ticket`** (`platform/cleaner.blood:103-104`, `why => why != Stop.Journal`). If another instance holds the journal, the user gets `Ticket` instead of `Running`; no journal content is read and no deletion occurs. Match `Stop.Running` explicitly.
- **`Engine.Win.past`/`reset` do not themselves re-check elevation or the clock**; `scan` and `run` do. Only reached through session paths after those checks in normal use, but direct layer callers can invoke `past`/`reset` while elevated or after a clock step. Consider gating them like `run` if the layer is a public boundary.
- **`Engine.Win.reset` and `past` open the journal and `reset_journal` can be called independently of an unlocked session** at the Blood service level; the `Cleaner` ticket/busy checks protect the front end, but layer callers are not restricted. This is the same structural concern as F6 for the journal, with no path to delete.

## Commands and evidence

- Worktree export `b4c7a04a869e4451bdafa7a8bedd0e59ebc277da` (`git rev-parse HEAD`), no source changes left in scratch export.
- `blood check` exit 0 (`ok: check`).
- `blood lint` exit 0 (`ok: 0 lint findings`).
- `blood test --no-color` exit 0: `ok listed=0 picked=202 executed=181 passed=202 failed=0 skipped=0 refused=0 cached=21`.
- Temporary scratch probe tests at the same commit (not committed; removed before final export check):
  - `zzreview C1 control names are refused`: failed at line 19 (`core.name_ok("a\u{85}")` true).
  - `zzreview elevated with unverifiable folders reports Elevated`: failed at line 39 (returned Preview, not `Stop.Elevated`).
  - `zzreview reset of a record at LAST_SEQ leaves a readable gap`: `reset_journal` returned true (line 49), post-reset `told` was `None` (line 51 failed).
  - `zzreview corrupt start in a near-full ring is lost`: post-corruption `told` was `Some` rather than `None` (line 75 failed).
- Read-only OS probes in scratch: opening `local` with the `pin_local` flags and sharing 3 allowed renaming its child `ezcleaner`; renaming the parent/ancestors failed with access denied.

## Mutants of my own (18; all killed by existing evals)

| # | File and mutation | Test | Result |
| --- | --- | --- | --- |
| 1 | `core/entry.blood`: ignore `changed_s` when choosing newest | `age uses the newest` | fail, line 11 |
| 2 | `core/names.blood`: disable superscript COM/LPT branch | `t0060` | fail, line 5 |
| 3 | `core/entry.blood`: make `.ReadOnly` `.Ignore` | `judge: links` | fail, line 55 |
| 4 | `platform/clock.blood`: drop lower `-DRIFT_MS` bound | `t0037 the two clocks` | fail, line 63 |
| 5 | `platform/scan.blood`: `private = false` instead of `guards.unsure` | scan sync-root/unreadable test | fail, line 200 |
| 6 | `platform/walk.blood`: never mark lower-case twins | `case twins` (`t0019`, `t0034`) | fail, both |
| 7 | `platform/walk.blood`: keep opening files after group taint | `t0035` | fail, line 21 |
| 8 | `platform/hold.blood`: skip `raw != item.seen.raw` | `hold: each fact` | fail, line 80 |
| 9 | `platform/run.blood`: disable `plan_barred` personal recheck | `t0029` | fail, line 27 |
| 10 | `platform/run.blood`: disable per-batch owner recheck | `t0047 a change during` | fail, line 80 |
| 11 | `platform/run.blood`: skip per-row `still(at)` (guarded by `at.tick_ms == 0`) | `t0047 a change during` | fail, line 71 |
| 12 | `platform/run.blood`: disable per-row restart `hit` | `t0047 ... thumbnail` | fail, line 121 |
| 13 | `platform/journal.blood`: remove full-ring torn exception | `t0059` | fail (`NotFound` on `get()?`) |
| 14 | `platform/journal.blood`: remove `seq > LAST_SEQ` check | `t0061 sequence near` | fail with `integer_overflow` in `ahead_torn` |
| 15 | `platform/journal.blood`: remove `data.len() > JOURNAL_BYTES` reset check | `t0044 ... longer file` | fail, line 48 |
| 16 | `platform/cleaner.blood`: omit `defer yield_desk` in `scan` | `t0056 scan and clean` | fail (`Stop`) |
| 17 | `platform/cleaner.blood`: omit `if heard { ticket = .None }` | `t0056 cancel inside` | fail, line 53 |
| 18 | `platform/store.blood`: omit `real_path(h)? == local` in `pin_local` | `t0058` | fail, line 17 |

The 18 existing evals are strong for the implemented guards, but none detects F1-F5; the probes above are the missing cases.

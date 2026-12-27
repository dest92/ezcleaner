Verdict: PASS
Reviewed-Commit: 5a656abcdcdab8458486d54275ce0848c1d039ff

# Engine review A: closing check for 0031

Scope: export of `feat/engine` at `5a656abcdcdab8458486d54275ce0848c1d039ff` in `F:/Trabajo/ezcleaner/.worktrees/_scratch/reviewer`; diff `b4c7a04a869e4451bdafa7a8bedd0e59ebc277da..5a656abcdcdab8458486d54275ce0848c1d039ff`, all product lines read. No worktree changes, no real clean, no elevation, no registry writes, no SUBST, no windows. Only Yard/TempDir operations inside the tests.

## Findings

None open. The six findings and three notes of review 0031 are closed; the extra product checks below found only notes and accepted scope.

## Closed findings (each probe repeated, and a mutant caught by committed tests)

- **F1 C1 controls (`core/names.blood:14-15`)** - probe: `name_ok("a\u{85}")`, `name_ok("a\u{9f}")` false, `name_ok("\u{a0}a")` true, `pending_target(... a\u{85} ...)` is `.Doubtful`; scratch `zz36` passed. Mutant removed the `0xC2` line: committed `t0062` failed both tests (`every C1 control is refused...`, `a pending restart with one could be anywhere`).
- **F2 elevated first (`platform/cleaner.blood:128-132`, `platform/job.blood:24`)** - probe with elevated `Machine.Hand` and a `Folders` layer failing every lookup returned `Stop.Elevated`; scratch `zz36` passed. Mutant removed `refuse_elevated()?` from `folders()`: committed `t0063` failed the scan and worker tests (2 failed).
- **F3 reset/sequence limits (`platform/journal.blood:31,200,213-220`)** - probe with old `std.u64.MAX / 2` and new limit minus one after `reset_journal` read back a sound journal with `gap=true`, and `begin()` restarted cleanly; scratch `zz36` passed. Mutant changed reset loop `< LAST_SEQ` to `<= LAST_SEQ`: committed `t0064` failed (`Lost` propagated).
- **F4 journal folder swap (`platform/native/journal.c:19-34`, `platform/store.blood:70-90`)** - committed `t0069` passed both tests: converting `local` or `ezcleaner` to a junction in place at either gap makes `hold_with` fail with `Stop.Journal` and leaves the far folder empty; committed `t0058` also passed. Mutant removed `FILE_OPEN_REPARSE_POINT` from `journal.c`: committed `t0058` failed. A second mutant removing only `if !direct(folder, dir)` survived `t0058`/`t0069`; that direct check is defense-in-depth, while the relative `NtCreateFile` open itself refuses the converted handle (`0xC0000280`) and creates nothing on the far side.
- **F5 oldest-record damage (`platform/journal.blood:159-171`)** - probe `zz36` with 8,151 records and corrupt slot 0 returned `None` (`Lost`), not a gap; scratch passed. Mutant restored `d >= SLOTS - BATCH`: committed `t0065` failed both tests. Accepted: damage to the single oldest record of a truly full ring is still told as a gap.
- **F6 private raw calls (`platform/delete.blood:11`, `platform/store.blood:10`, `platform/win.blood:14,38,51,57,64-69`)** - committed `t0067` passed. Mutant changed `DeleteApi` from `priv` to `pub`: committed `t0067` failed. External compile probe confirmed `platform.DeleteApi` is `unbound_name`, `platform.Native.DeleteApi` is a type mismatch, and `needs { platform.Native }` / `platform.Windows` alone cannot name a call.

## Notes closed or checked

- **`Disk.open_dir` identity (`platform/disk.blood:47-55`)** - committed `t0068` passed; mutant removed the low/high identity comparison: committed `t0068` failed. All `open_dir` callers updated (`walk.blood:98` passes `sub.seen.id`).
- **`Cleaner.damaged` reason (`platform/cleaner.blood:103-106`)** - committed `t0066` passed (`Running` for held journal, `Ticket` for sound). Mutant restored `why => why != Stop.Journal`: committed `t0066` failed.
- **`Engine.past`/`reset` elevated (`platform/run.blood:26-34`)** - committed `t0063` third test passed (`past`, `reset`, `damaged` all `.Elevated` with `Store.Untouched`). Mutant made `not_elevated()` a no-op: committed `t0063` failed at the `Store.Untouched` trap. Note: `past`/`reset` still do not compare clock; they do not delete and `run` rechecks the scan clock.
- **`claim` free/busy cleanup (`platform/cleaner.blood:151-158`)** - moving `d.busy = true` inside `if free` is behaviorally identical to the old code (`busy` was already true when `free` was false); no behavioral mutant exists to be caught. A trap still skips `defer` in Blood; native traps abort the process, so it remains a test/future-catchable-trap note, not a v1 fault.
- **`Engine.Win.reset`/`past` independent of session** - still callable as layer API without a `Reset` ticket; they touch only the journal, and no path to deletion. Remaining note.

## Extra required checks

- **Journal restart of numbering past half (`Journal.begin`, `platform/journal.blood:213-227`)**: `LAST_SEQ = 1 << 62`; when `j.next > LAST_SEQ / 2`, `begin` sets `phase = Dead`, calls `wipe()` (one `Store.put(0, zeros)` and `flush`), resets `next = 0`, then appends/flushes `Start`; failure of wipe leaves `begin` failed and retry refused. I cut power (scratch `zz36wipe`, removed afterward) with a sound journal carrying an unreported `Intent` term:
  - kept 0 bytes of the wipe: old journal is read, `unknown=1, gap=false` (the prior result already had to be reported before the confirmed clean per `docs/safety.md:82`);
  - kept 1/127/128/129 bytes of the zero write: `journal()` returns `Lost` (`None`), never a sound journal with a hidden unknown;
  - kept >=256 bytes (all existing records zeroed in the test data): blank full reservation reads sound with `unknown=0, gap=false`, which is the old result cleared at the user's next confirmed clean, before any new `Start`/`Intent`, so no new unresolvable row exists yet.
  No unreported unknown can be lost: `begin` runs only after the previous unknown was reported, no intent of the new run exists before `Start`, and a cut leaves blank/damaged or already-reported old records. The reset path keeps its stronger sector-ordered guarantee separately.
- **Private raw calls, `platform.Native`, `platform.Windows`** - existing production packages cannot call any platform extern service: direct service names are unbound outside `platform`, bundle fields cannot be selected (`type_mismatch`), and `needs { platform.Native }` only carries capability. Outside packages can still declare their own `extern service` for a symbol if they add it to their own `package.blood` `ffi: Ffi { symbols: [...] }` (compiler `blood build` enforces the manifest; `blood check` alone does not), and existing `regressions` already declares `Reader` with `CreateFileW`/`CloseHandle` plus `.Fs` for tests. This is a source/manifest change outside the platform lock, not reachable through `platform.Native`/`Windows`. Note: `docs/architecture.md:89` wording "Every `extern service` is private to `platform`" is broader than the repo (`regressions.Reader` is private to the regressions test package); it means every platform Windows service is private, and no external package can call them.
- **Changed `platform/gate_tests.blood`** - tighter overall: `journal_only` now lists `ez_journal_at` (not `CreateDirectoryW`), checks `JournalApi.open_in` exactly twice and `WriteFile` once, pins the native `journal.c` flags/call counts and bans delete/write names, and `t0067`/gate checks enforce private declarations. The `make_dir` exception at line 67 applies only to `delete.blood` (`extern service DeleteApi`, now also hosting yard folder creation); `CreateDirectoryW` is no longer pinned to a single file by name, but any new `make_dir` call outside `delete.blood` is still banned. This is a note on the tripwire's text granularity, not a looser safety path.
- **`open_dir` caller/contract** - volume is intentionally not compared; relative opens stay on the parent volume, and low/high IDs are compared. All call sites compile and `t0068` covers a replacement after listing.
- **All gates once (clean target)**: `sh .../heavy.sh just check-all` exited 0; `blood check` ok; `blood lint` `ok: 0 lint findings`; `blood test` `picked=216 executed=216 passed=216 failed=0 skipped=0 refused=0`; Python `scripts/tests/test_integrate.py` 11 tests OK.

## Environment and cleanup

Windows 11 x64, Blood 0.0.23, Python 3.13; all runs headless/commands from the scratch export. Temporary `probe` package removed, temporary `zz36`/`zz36wipe` test files removed, `workspace.blood` restored, scratch export deleted.

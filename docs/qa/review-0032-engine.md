# Review 0032: Deletion engine adversarial review (real NTFS)

Verdict: FAIL
Reviewed-Commit: 5a656abcdcdab8458486d54275ce0848c1d039ff

2026-12-26. Independent adversarial review of `feat/engine` (`5a656abcdcdab8458486d54275ce0848c1d039ff`, following initial run on `6938716e34ed4a9885c52a0bec67b149730d7990`) in a scratch export deleted at the end. Production lock `RELEASED = false` was never changed; every deletion ran inside a `Yard` in a `TempDir` created by our tests, with untouched canaries compared byte-for-byte on both sides of the yard. No user folders, registry, SUBST, elevation or windows were touched.

The deletion engine itself (pinning, verification, `ez_hold_at`, `Fence`/`RELEASED` lock, concurrent NTFS races, odd objects, real-deletion kills, and `ez_journal_at` folder-swap hardening) held across every attack we threw at it. The review fails on **two journal-truth blockers in `platform/journal.blood`** (reproduced on real `Store.Win` files at `5a656ab`) that both hide real damage and invent fake crash gaps on subsequent clean runs.

## Blockers

### B1 [invented journal truth & false test claim] `platform/journal.blood:149-155, 188, 213-222` & `regressions/t0042_journal_tests.blood:61`: A recovered torn write (or a cut reset) is never cleared and invents a fake `gap` on every later lap of the ring

- **Evidence (real `Store.Win` at `5a656ab`):**
  1. `z_5a_2_journal_wrap_torn`: Run 1 cleans 1 row (`seq 0..2`). Corrupt slot 3 (`0xAA`, 60 bytes, simulating a torn intent). Reopening reports `gap == true, unknown == 0` and sets `next = 67` without clearing slot 3. Run 63 completely clean, fully settled batches of 64 (`seq = 67..8,131`, ending at slot `8,131`, 64 slots before slot 3). Reopening real `Store.Win` failed `assert after.unknown == 0 && !after.gap` — **`after.gap` returned `true` after a 100% clean run**.
  2. `z_5a_4_reset_cut_leaves_poison`: Create a 1 MiB journal with 2 batches, spoil slots 0 and 64 (`byte = 9`, `Lost`). Cut `reset_journal()` after its first `flush()` (`Store.put(0, fresh)` + `flush()` succeed; the 1 MiB wipe fails). Reopening treats the half-reset as sound (`gap = true, next = 8,257`) without clearing slot 64. After 63 clean batches of 64 + 1 batch of 36 (`seq = 8,257..16,393`, ending at slot 9, 55 slots before slot 64), reopening failed `assert after.unknown == 0 && !after.gap` — **the unwiped slot 64 invented a fake `gap = true` on a clean run**.
- **Failure scenario:** Because `look_back` advances `next = last + BATCH + 1` whenever `gap` is true and `Journal.begin()` never zeroes the skipped torn window, any recovered torn write stays on disk. Whenever a clean run later ends within `BATCH` (64) slots before that old slot, `ahead_torn` invents a fake crash gap and `next = last + 65` leaps right over the poisoned slot again — repeating the fake crash report on every lap forever. This also makes the test name `"t0042 what a torn write left behind is not reported twice"` (`regressions/t0042_journal_tests.blood:61`) false, because `t0042` runs only one 1-row clean afterward and never wraps around.
- **Smallest fix:** In `Journal.begin()` (`platform/journal.blood:213-222`), when recovering from a gap, zero and flush the skipped torn window `(last + 1 .. last + BATCH)` before (or together with) writing `.Start`. Combined with B2 below, a half-completed `reset_journal()` with unwiped garbage beyond slot 64 also remains `Lost` so the reset finishes wiping all 1 MiB.

### B2 [hidden journal damage] `platform/journal.blood:127-146`: Corruption anywhere outside `[Start..last]` and `[last+1..last+64]` is silently reported as sound

- **Evidence (real `Store.Win` at `5a656ab`):**
  - `z_5a_3_journal_hidden_damage`: Run 1 cleans 1 row (`seq 0..2`). Overwrite 10 KB (80 slots, slots `200..279`) of the real journal file with `0x5A`. Reopening real `Store.Win` failed `assert (try platform.journal()).is_err()` — `platform.journal()` returned `Ok(Journal { unknown: 0, gap: false, next: 3 })`.
- **Failure scenario:** Up to ~1,039 KB of corruption in a 1 MiB journal outside the last run is silently accepted as completely healthy; `Cleaner.damaged()` refuses to offer a reset (`Stop.Ticket`); and when later clean runs advance within 64 slots of the corrupt region, `ahead_torn` suddenly invents a fake crash `gap = true` on a clean run and leapfrogs over the damaged slots.
- **Smallest fix:** In `judge(data)` (`platform/journal.blood:127-146`), scan every slot `i` in `0..SLOTS`: any slot where `slots[i]` is `.None` and `!blank(data[i*RECORD..(i+1)*RECORD])` outside the single allowed torn window (`(seq + 1 .. seq + BATCH) % SLOTS` ahead or `(seq - BATCH + 1 .. seq) % SLOTS` behind) must `fail Lost {}`.

## What held on real NTFS (`5a656ab` and `6938716`)

- **`just check-all` on `5a656ab`:** exit 0 (`blood check`, `blood lint` 0 findings, `blood test` 216/216 passed, `test_integrate.py` 11/11 OK).
- **B1 with restored `ChangeTime` (`z_5a_1_b1_and_odd` on `5a656ab`, `z_atk1_b1` on `6938716`):** Moving a scanned empty directory, parent+child directory, or Temp group directory outside the yard, restoring exact `FILE_BASIC_INFO` (including `ChangeTime`), and planting a junction at the old path resulted in `Skipped`, zero deletions outside the yard, and exact canary bytes preserved on both sides.
- **B2 (`t0027`):** Running `.exe` (CWD elsewhere), `LoadLibraryW`-loaded `.dll`, CWD-only process, and open file all protected their entire Temp groups (`Skipped(.Busy)`), leaving unrelated Temp groups cleanable.
- **Concurrent NTFS races (`z_5a_5_races` on `5a656ab`; `z_atk5_concurrent_races` on `6938716`):**
  - On `5a656ab`: **189 live `Cleaner.scan -> Cleaner.clean` rounds** against **27,306 concurrent NTFS mutations** (atomic replaces, renames out to `saved`, hard links to outside canary, size growth/rewrites, parent moves with restored `ChangeTime` + junction planted, junction to outside canary dir, late children in empty dirs, Temp group churn): `194 Requested`, `1,356 Skipped`, **300 moved-out paths checked with `MISSING_MOVED=0`**, **0 outside/inside canary changes**, **0 stops/crashes**.
  - On `6938716`: **367 rounds**, **41,066 mutations**, `390 Requested`, `2,610 Skipped`, **400 moved-out paths checked with `MISSING_MOVED=0`**, **0 canary losses**.
- **Odd objects (`z_5a_1_b1_and_odd`, `z_atk2_odd_objects`, `t0050`, `t0051`):** Hard links to outside canaries, extra ADS streams and >64 KiB stream overflow, sparse and compressed files, read-only files and read-only directories, non-Microsoft reparse tags (`0x0000_0012` / `0x1000_0123`), >350-char long-path files and empty directories, late children in empty dirs, and all **16 open-file share modes** (`0..7` for both `GENERIC_READ` and `GENERIC_WRITE`) all behaved safely with zero canary loss. (Case-sensitive NTFS dirs could not be enabled without elevation on this host: `fsutil file setCaseSensitiveInfo` returned `0x00000005`; `t0019` and `t0034` cover case twins via fakes.)
- **Real-deletion process kills (`t0052` on `5a656ab`; `z_atk6_real_crash_yard` on `6938716`):** Killed with SIGKILL across every journal write/flush and mid-batch during real Yard deletions (14 steps including `mid_b1: del=11 unk=64` on `6938716`, and all 10 two-batch states in `t0052` on `5a656ab`): zero deletions before intent flush, every deleted file accounted for in journal, zero replay on reopen, canaries intact.
- **Journal folder swaps, nested/repeated calls, second instance (`t0056`, `t0057`, `t0058`, `t0069`, `t0048`, `z_5a_1_b1_and_odd`):** In-place junction conversions at both `hold_with` gaps fail with `Stop.Journal` and write nothing to the target; repeated categories deduplicate cleanly; nested `Cleaner` calls from callbacks return `Stop.Running`; second `Store.Win` holder gets `Stop.Running`.

## Fixed between `6938716` and `5a656ab`

- Real-deletion crash testing added (`crash/clean.blood`, `t0052`), replacing the file-touching proxy in `t0043`.
- Journal open race between `direct()` and `CreateFileW` closed via relative `ez_journal_at` (`platform/native/journal.c`, `platform/store.blood`, `t0058`, `t0069`).
- Raw Win32 services made private to `platform` behind `platform.Native` / `platform.Windows` (`t0067`).
- `Disk.Win.open_dir` now verifies listed 128-bit ID (`t0068`); `Cleaner.Live` rejects re-entrant calls (`t0056`) and deduplicates repeated categories (`t0057`); `Engine.Win` checks elevation before `past()` and `reset()` (`t0063`).

## Five random contract rows checked (`docs/safety.md` -> tests at `5a656ab`)

1. **S05** (`t0050`, `t0026`): Proves unknown non-MS reparse tags and `P`/`U`/`O` attributes at two depths before and after scan, plus junction swaps. (See note on `t0050:82` below.)
2. **S06** (`t0051`, `platform/stream_tests.blood`, `platform/hold_tests.blood`): Proves >64 KiB truncated stream lists on file and empty dir, hard links, extra streams, late child, and error 38 on file vs dir. Holds.
3. **S07** (`t0049`, `core/core_tests.blood`): Proves 604,799/604,800/604,801 boundaries, missing/future times, each of the 3 times newest, and a real 2001-dated file moved into Temp today rejected as `Recent`. Holds.
4. **S09** (`t0026`, `t0045`, `platform/hold_tests.blood`): Proves replaced file, changed size/times/attrs/ID, parent pin vs sibling save, and junction swaps. (Note: `t0026` does not restore `ChangeTime` after `Fs.rename`; our `z_5a_1_b1_and_odd` verified the code holds with `ChangeTime` restored.)
5. **S12** (`t0052`, `t0042`, `t0043`, `t0044`, `t0055`, `t0059`, `t0065`): `t0052` proves real-deletion SIGKILL boundaries; `t0042`'s `"what a torn write left behind is not reported twice"` overclaims (see B1).

## Notes (not blocking)

- `regressions/t0050_foreign_marks_tests.blood:82`: `assert (r.outcomes[i] == .Requested) == r.rows[i].ends_with("near") || r.rows[i].contains("\\Temp\\")` is always true for any Temp row; lines 83–84 still assert on-disk existence of every `kept` and `gone` file.
- `platform/walk.blood:45`: `if grouped && walk.stopped { return }` skips `plan_cut(mut walk.plan, from, places)`, so a cancelled Temp scan's `Preview.rows` can include the partial group's rows (safe because `ticket` is `.None` when `cancelled`).
- `platform/cleaner.blood:100-115`: `damaged()` does not re-check `d.cancelled` before storing `d.reset` if `cancel()` runs concurrently on another thread (`Reset` cannot clean).
- `platform/native/journal.c:26`: Adding `FILE_OPEN_NO_RECALL` in the `!folder` (`FILE_NON_DIRECTORY_FILE`) branch would match `open.c` and `clean.c`.

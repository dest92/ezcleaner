# Engine Review B4 (Real NTFS Adversarial Review)

Verdict: PASS
Reviewed-Commit: 8decac0ae6482e071cc31efc6027b5cd3ef497c4

- **Diff audited:** `5a656ab..8decac0ae6482e071cc31efc6027b5cd3ef497c4` (`910deb0a300140e781ec9510e326b7960834ed8f` two-page journal + `8decac0ae6482e071cc31efc6027b5cd3ef497c4` confirmed removal & window needs).
- **Hard limits observed:** `RELEASED = false` untouched in `platform/delete.blood`; every deletion ran inside a `Yard` created in a fresh `TempDir`; no real user folders touched; no SUBST, registry writes, elevation, or desktop windows. All scratch exports and temporary directories removed at end.

## 1. Gates (`just check-all` on `8decac0ae6482e071cc31efc6027b5cd3ef497c4`)

Executed on a clean export in `F:/Trabajo/ezcleaner/.worktrees/_scratch/neon` via `sh F:/Trabajo/ezcleaner/.worktrees/_briefs/heavy.sh just check-all`:

- `blood check`: `ok: check`
- `blood lint`: `ok: 0 lint findings`
- `blood test`: `ok listed=0 picked=221 executed=221 passed=221 failed=0 skipped=0 refused=0`
- `python scripts/tests/test_integrate.py`: `Ran 11 tests in 11.933s — OK`

## 2. Review 0032 B1 & B2 Repeated on Real `Store.Win` (Two-Page 8 KiB Format)

Tested directly against real `platform.Store.Win` on NTFS (`z_b4_1_journal_b1_b2_real_win`):

- **B1 (torn pages, cut resets, sequence wrap):**
  - Spoiled page 0 (`384..444 = 0xAA`) and page 1 (`4096 + 384..444 = 0xAA`) after a real run -> `journal()` reported `gap = true` persistently until the next confirmed clean, then stayed `unknown = 0, gap = false` across `1 + 63 + 2` batches of 64 rows (4,224 rows) with zero re-reporting.
  - Spoiled both pages (`raw[100] ^= 0xFF`, `raw[5000] ^= 0xFF`) -> `journal()` failed `Lost`; `reset_journal()` cut at flush (`CutAt(1)`) left a valid `Reset` page with `gap = true`, followed by 65 clean batches of 64 rows ending `unknown = 0, gap = false`.
  - Truncated file (`5,000` bytes) with `reset_journal()` cut after first flush (`CutAt(2)`, before extending page 1 to 8 KiB) -> stayed `Lost` (never clean, never resurrected old run); completing `reset_journal()` restored 8,192 bytes with `gap = true`, followed by 65 clean batches ending `unknown = 0, gap = false`.
  - Sequence wraparound `[page 0: u64::MAX - 1 (Settled), page 1: u64::MAX (Intent, 2 rows)]` on real `Store.Win` -> reported `unknown = 2, gap = false`, then 3 clean batches crossing `0 -> 1 -> ...` ended `unknown = 0, gap = false`.
- **B2 (hidden damage anywhere in the 8 KiB file):**
  - After a real 64-row run on `Store.Win`, corrupted every 512-byte sector `0..16` individually by both XOR (`^= 0x5A`) and full-sector zeroing (`0x00`) -> all 32 cases reported `gap = true` (zero hidden damage).
  - Corruption spanning both pages (`4040..4140`), truncated file (`8,191` bytes), and oversized file (`8,193` bytes) all failed `Lost`; `reset_journal()` refused the `8,193`-byte file.

## 3. `.Removed` vs `.Requested` on Real NTFS

Verified via deterministic `platform` unit checks (`z_b4_0_gone_deterministic`) and full `Cleaner` runs (`z_b4_2_removed_vs_requested`), checking directory listings (`std.sys.Fs.list`) while handles/mappings remained open and byte-comparing inside-yard and outside-yard canaries:

| Scenario | Observed Outcome | Disk & Safety Verification |
| --- | --- | --- |
| File held open with `FILE_READ_ATTRIBUTES` (`0x80`) + `FILE_SHARE_READ\|WRITE\|DELETE` | `.Requested` | Still listed in directory while held; vanished immediately when handle closed |
| File held open with `0` access + `FILE_SHARE_READ\|WRITE\|DELETE` | `.Requested` | Still listed in directory while held; vanished immediately when handle closed |
| File held open with `GENERIC_READ` + `FILE_SHARE_READ\|WRITE\|DELETE` | `.Skipped(.Busy)` | File remained untouched on disk |
| Empty folder held open with `FILE_READ_ATTRIBUTES` (`0x80`) + `FILE_SHARE_READ\|WRITE\|DELETE` | `.Requested` | Still listed in directory while held; vanished immediately when handle closed |
| Plain file & unheld empty folder | `.Removed` | Gone from directory listing |
| Memory-mapped RO (`PAGE_READONLY` + `FILE_MAP_READ`, file handle closed) | `.Skipped(.Denied)` | Still listed while mapped; untouched |
| Memory-mapped RW (`PAGE_READWRITE` + `FILE_MAP_WRITE`, file handle closed) | `.Skipped(.Busy)` | Still listed while mapped; untouched |
| Hard link in yard pointing to outside canary | Skipped (not offered) | Outside canary byte-for-byte intact |
| Parent move attempted while pinned (`Fence.Count` probe) | `.Removed` | `MoveFile` failed (`moved = false`), sibling rename save succeeded (`saved = true`) |
| Parent moved outside yard before `act()` | `.Skipped(.Changed)` | Moved parent and child byte-for-byte intact |
| Immediate same-name replacement (new file, new dir with child, hard link to outside canary, junction to outside canary dir — both deterministic between `finish()` and `gone()` and concurrent spin) | `.Removed` | All reborn objects and outside link/junction targets 100% untouched; `gone()` never deleted, followed a link, or disturbed new files |
| Antivirus-like background reader (`120` files; `139` `FILE_READ_ATTRIBUTES` opens + `164` `GENERIC_READ` + `ReadFile` opens) | `119` `.Removed`, `0` `.Requested`, `1` `.Skipped(.Busy)` | `false_rem = 0` checked live while reader ran; zero canary damage |

## 4. Concurrent NTFS Races (~60s), Process Kills, and Restored-Time B1

- **~60s concurrent real-NTFS race storm with real `Store.Win` journal (`z_b4_5_races_60s`, 58s active loop):**
  - `ROUNDS=974`, `REM=2025`, `REQ=945` (from `13,786` concurrent `FILE_READ_ATTRIBUTES` + `FILE_SHARE_DELETE` holds), `SKIP=6898`, `OPS=137951` concurrent NTFS mutations, `MOVED=400`, `MISSING_MOVED=0`, `REBORN=975` immediate `CREATE_NEW` same-name recreations.
  - `BAD=false`, `J_ERR=false`, `RACER_OK=true`. Every outside canary (`canary_out.txt`, `hl_canary.txt`, `canary_dir\secret.txt`) and inside canary (`Kept\canary_in.txt`) matched byte-for-byte after every round; real `Store.Win` journal ended `unknown = 0, gap = false`.
- **Real-deletion process kills at every boundary (`z_b4_4_real_kills_all_steps`):**
  - Built `crash` binary and killed across all **38** boundary steps (**11** distinct `(seq, gone, unknown)` states).
  - At every step, raw 8 KiB `ezcleaner\journal` page bytes matched on-disk file presence and manifest IDs; reopening `Store.Win` twice reported exact `unknown` and `!gap`, touched zero files (no replay), and left all outside canaries intact.
- **Restored-time attack (`z_b4_3_restored_time_b1`):**
  - Moved scanned empty dir, Shader parent+child, and Temp group outside the yard, restored exact `FILE_BASIC_INFO` (including `ChangeTime`) via `SetFileInformationByHandle`, and planted NTFS junctions at the old paths -> all `.Skipped`, zero outside deletions, all canaries intact.

## 5. Docs, `Regression-Change` Audit, and Mutation Testing

- **`docs/safety.md` and `docs/architecture.md`:** Every statement about the two-page 8 KiB journal (`virgin`, page layout, `xxh64` content-derived fill + checksum, neighbor sequence wraparound, reset ordering, gap/unknown semantics) and about `.Removed` vs `.Requested` (step 6 relative `FILE_READ_ATTRIBUTES` look with `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL` while parents are held, `borrado` / freed space only for `.Removed`, `go(finished)`, deduplicated paths in `Plan.row`) matches the code.
- **`Regression-Change` audit (all 23 changed evals across `910deb0a` and `8decac0a`):** None weakened. `t0042`, `t0050`, `t0054`, `t0055`, `t0061`, and `t0065` are strictly stronger (e.g., `t0054` now enforces `lost == 0` and checks unknown+results even on gaps; `t0050` fixed the tautological `||` assertion; `t0065` checks all 16 sectors with `0` and `9`; `t0075` adds exhaustive 256-subset sector-cut model checks plus 8,192-byte B2 checks), and `t0026/27/45/46/47/49/51` tightened `.Requested` assertions to `.Removed`.
- **14 mutants in the changed lines (run against the commit's own test suite only, scratch tests removed first): 13 KILLED, 1 SURVIVED.**
  - `M01_pair_neighbors` (`platform/pages.blood:14`, `follow(a) == b` -> `a != b`): **KILLED** (`platform/journal_tests.blood`)
  - `M02_placed_parity` (`platform/pages.blood:25`, drop `if n % 2 == at`): **KILLED** (`platform/journal_tests.blood`)
  - `M03_follow_wrap` (`platform/pages.blood:29`, `0` -> `std.u64.MAX`): **KILLED** (`regressions/t0064`)
  - `M04_seal_fill_zero` (`platform/pages.blood:35`, `fill = 0`): **KILLED** (`regressions/t0075.every_cut`)
  - `M05_decode_result_zero` (`platform/journal.blood:83`, drop `r == 0`): **KILLED** (`platform/journal_tests.blood`)
  - `M06_unreserved_partial_8k` (`platform/journal.blood:99`, reject 8 KiB partial): **KILLED** (`regressions/t0075`)
  - `M07_judge_reset_gap` (`platform/journal.blood:121`, drop `|| p.step == .Reset`): **KILLED** (`platform/journal_tests.blood`)
  - `M08_reset_seq_above_other` (`platform/journal.blood:135`, `seq = 0`): **KILLED** (`regressions/t0055`)
  - `M09_gone_catch_true` (`platform/hold.blood:75`, catch returns `true`): **KILLED** (`regressions/t0077`)
  - `M10_gone_invert_id` (`platform/hold.blood:77`, `!=` -> `==`): **KILLED** (`platform/hold_tests.blood`)
  - `M11_walk_cancel_partial_group` (`platform/walk.blood:45`, drop `plan_cut`): **KILLED** (`regressions/t0076`)
  - `M12_cleaner_damaged_cancel` (`platform/cleaner.blood:112`, `if !offered(desk, r) { fail Stop.Ticket }` -> `let _ = offered(desk, r)`): **SURVIVED** (see Note 1)
  - `M13_run_go_count_zero` (`platform/run.blood:92`, `go(r.out.len())` -> `go(0)`): **KILLED** (`regressions/t0076`)
  - `M14_open_c_non_dir_on_gone` (`platform/native/open.c:39`, `what == PLAIN_FILE` -> `what != FOLDER`): **KILLED** (`platform/hold_tests.blood`)

## 6. Non-Blocking Notes

1. **Survived mutant `M12` (`platform/cleaner.blood:112`, `platform/cleaner_tests.blood:4-12`):** `cleaner_tests.blood` unit-tests `offered(desk, r)` directly rather than calling `Cleaner.damaged()` with a fake `Engine.past()` that triggers `Cleaner.cancel()`. Even under the mutant, `offered` withholds `d.reset` so `Cleaner.reset(r)` still fails `Stop.Ticket`, so no unsafe reset can occur; driving `Cleaner.damaged()` through a fake `Engine` would kill `M12` as well.
2. **All-8,192-zero file (`platform/journal.blood:96-101`):** `unreserved()` treats an all-zero 8,192-byte file as an unfinished first reservation (`unknown = 0, gap = false`), because NTFS can extend file length to 8,192 zeros before data sectors flush on first-ever creation (tested in `t0075`). Once any run writes an intent (`seq >= 3`), zeroing any single page or sector is detected as `gap = true`; only zeroing all 8,192 bytes matches `unreserved()`.
3. **Minor stale doc-comments in `platform/run.blood:1,8`:** Line 1 still says `"steps 1 to 6 of docs/safety.md"` (now 1 to 7) and line 8 says `"whether records were lost"` (now pages).

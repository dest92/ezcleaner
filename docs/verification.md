# What is proven, tested and assumed

**Proven.** Lean checks these statements about [a small model](../formal/Model.lean) of the v1 rules, for every disk, history and row in the model:

- A cleaning step removes at most one object. That object was in a preview whose ticket was confirmed while it was live, and it still has the ID and recorded data of that preview.
- At that moment it is a file or an empty folder, with one link, all its checks known and passed, not busy, not protected and not a root. No parent is a link, protected, busy, unknown or swapped, and the parents lead to an allowlisted root.
- Its three times exist and were not in the future when the scan started. In Temp all three were then at least 604,800 seconds old. Ages are always measured from that one moment, also while cleaning.
- A scan whose clock went back or jumped by more than a second gives no preview. Since its start the clock must not have done so either when an object is removed.
- Every row of a preview had already passed those checks, except the ones for programs using it, which only happen while cleaning.
- A row of the two v1 kinds is never removed by an elevated run.
- A new scan cancels what was confirmed before. Without a confirmation, cleaning changes nothing. A used or reset ticket never loads work again. Each step takes one row off the queue, also when it skips it.
- When a Temp row was shown, every listed member of its group was at least a week old, not a link, not protected and fully checked.
- Undoing a setting restores the exact old value when the record is trusted, the user confirms and the live value is still ours. In every other case it refuses.

**Tested.** Generated vectors compare the Blood functions `eligible` and `allow` with the model for all 1,280 inputs, and `age` for 343 combinations of times around each limit. This runs on an [example](../.claude/skills/safe-testing/examples/policy.blood), and on production `core` as soon as it has policy or age code. While the gate prints `PENDING`, the product is **not** checked.

**Assumed.** That Windows reports the truth to `platform`, that `platform` fills in every fact correctly, and that Lean, the Blood compiler and the file system work. Nothing here says that a file is unimportant: a week-old Temp file can still matter to someone.

## Run it

Needs Lean 4.37.1 through elan and Blood 0.0.23. It takes about 20 seconds on a 32-thread PC, runs at most 8 Lean processes at a time, allows each test 180 seconds and never runs a cleaner.

```powershell
cd formal/gate; blood test --show-output
```

| Test | Passes only if |
| --- | --- |
| `model: proofs, axioms and vectors` | Every theorem compiles, is listed in [Audit](../formal/Audit.lean) and uses only Lean's three standard axioms. The committed [vectors](../formal/vectors_tests.blood) are current |
| `model: every weakened guard is caught twice` | For each of 50 [weakened guards](../formal/gate/mutants_tests.blood), Lean decides that a concrete [witness](../formal/Witness.lean) is false, and a general [theorem](../formal/Proofs.lean) stops compiling |
| `policy: the example agrees with the model` | The vectors pass on the VM and natively, and each of 14 weakened guards fails them. A shorter list of guards fails |
| `core: production agrees with the model` | The same for `core`. Code that does not match fails. Prints `PENDING` only while `core` has neither `policy.blood` nor `entry.blood`, and no `allow` or `age` elsewhere |

A witness decided false is real evidence. A theorem that stops compiling can also mean that only its proof needs work, so the gate asks for both.

After a reviewed change to the model, join `Model.lean` and `Generate.lean` without its import, run the result with `lean --run` in `formal/`, and save the output as `vectors_tests.blood`.

## Outside the model

These rules of `docs/safety.md` have no theorem. Each needs the named Blood test before the engine may delete anything outside a TempDir. Most of these tests exist today; the next section maps them by file.

| Rule | What the model leaves out | Test |
| --- | --- | --- |
| S18 Temp group | It checks the listed group at the scan only. It does not prove the list is complete, nor repeat the check, test contention (also for a running program or loaded DLL, t0027) or skip the rest of the group when cleaning. Read-only folders are part of "all checks passed" | `group` |
| S11 busy or refused | A busy object is a fact given to it. A refusal by Windows, and never retrying, are not modelled | `sharing`, `dispose` |
| S21 clock | A bad clock at the end of the scan gives no preview (t0028), and a later one refuses the row. Stopping the whole run is not modelled, nor repeating a torn clock sample | `times` |
| S19, S20 | Pending restarts, including `..` entries, new names inside a group and thumbnails, and running owners are part of "all checks passed" | `pending`, `owners` |
| S02 to S06 | Names, volumes, links, cloud entries (also `PINNED` and `UNPINNED`), streams and redirected personal folders (t0029) are facts given to it. A slot is one exact name, so aliases and case twins do not exist. "Empty folder" is a label, not a listing | `roots`, `names`, `junction`, `shape` |
| S09 deletion | The last check and the deletion are one step. A change between them is an accepted risk. A folder swapped for a junction (t0026) appears only as a different ID or parent | `identity`, `sharing`, `dispose` |
| S12, S23 journal | No journal, flush, torn record, full disk or second instance. Reset simply forgets the queue | `torn`, `full`, `second` |
| S14 ticket | Tickets are counters. Randomness, expiry by `GetTickCount64`, the selection and two simultaneous clicks are not modelled | `grant` |
| S22 report | What the user is told | `report` |
| S13 settings | One value at a time. Partial writes, rollback, the checksum and the checks on the record file are not modelled | `restore` |
| Elevated work | The decision function keeps the inputs, but v1 has no such code and `docs/advanced.md` is not approved | none in v1 |

### Tests today

The Lean policy and age vectors run in `formal/gate/gate_tests.blood`. The required Blood test groups above exist today in these files; no file is named after each group.

| Group | Files today |
| --- | --- |
| `group` | `platform/scan_tests.blood`, `platform/win_tests.blood`, `regressions/t0005_recent_directory_tests.blood`, `regressions/t0018_unchecked_subfolder_tests.blood`, `regressions/t0021_link_disqualifies_group_tests.blood`, `regressions/t0027_group_in_use_tests.blood`, `regressions/t0035_disqualified_groups_tests.blood`, `regressions/t0045_run_tests.blood`, `regressions/t0046_refused_rows_tests.blood`, `regressions/t0047_state_after_preview_tests.blood`, `regressions/t0049_moved_in_today_tests.blood`, `regressions/t0077_removed_tests.blood` |
| `sharing` | `regressions/t0027_group_in_use_tests.blood`, `regressions/t0046_refused_rows_tests.blood`, `regressions/t0077_removed_tests.blood` |
| `dispose` | `platform/gate_tests.blood`, `platform/hold_tests.blood`, `regressions/t0026_swapped_folder_tests.blood`, `regressions/t0031_relative_open_tests.blood`, `regressions/t0045_run_tests.blood`, `regressions/t0046_refused_rows_tests.blood`, `regressions/t0077_removed_tests.blood` |
| `times` | `core/core_tests.blood`, `platform/listing_tests.blood`, `platform/scan_tests.blood`, `regressions/t0005_recent_directory_tests.blood`, `regressions/t0028_clock_step_in_scan_tests.blood`, `regressions/t0037_one_clock_tests.blood`, `regressions/t0049_moved_in_today_tests.blood` |
| `pending` | `platform/machine_tests.blood`, `platform/machine_win_tests.blood`, `platform/scan_tests.blood`, `regressions/t0016_pending_prefixes_tests.blood`, `regressions/t0032_pending_doubt_tests.blood`, `regressions/t0041_skips_shown_tests.blood`, `regressions/t0047_state_after_preview_tests.blood` |
| `owners` | `platform/scan_tests.blood`, `platform/win_tests.blood`, `regressions/t0017_skipped_cache_tests.blood`, `regressions/t0047_state_after_preview_tests.blood` |
| `roots` | `platform/roots_tests.blood`, `platform/win_tests.blood`, `platform/scan_tests.blood`, `regressions/t0029_personal_alias_tests.blood`, `regressions/t0034_surviving_mutants_tests.blood` |
| `names` | `core/core_tests.blood`, `regressions/t0019_case_twins_tests.blood`, `regressions/t0026_swapped_folder_tests.blood`, `regressions/t0031_relative_open_tests.blood`, `regressions/t0034_surviving_mutants_tests.blood`, `regressions/t0036_small_protections_tests.blood`, `regressions/t0060_superscript_devices_tests.blood`, `regressions/t0062_c1_controls_tests.blood`; the short-name root case has no test yet |
| `junction` | `platform/win_tests.blood`, `platform/store_tests.blood`, `platform/store_gap_tests.blood`, `regressions/t0026_swapped_folder_tests.blood`, `regressions/t0031_relative_open_tests.blood`, `regressions/t0050_foreign_marks_tests.blood`, `regressions/t0058_journal_folder_tests.blood` |
| `shape` | `platform/listing_tests.blood`, `platform/stream_tests.blood`, `platform/win_tests.blood`, `platform/hold_tests.blood`, `regressions/t0018_unchecked_subfolder_tests.blood`, `regressions/t0021_link_disqualifies_group_tests.blood`, `regressions/t0036_small_protections_tests.blood`, `regressions/t0045_run_tests.blood`, `regressions/t0051_many_streams_tests.blood` |
| `identity` | `platform/disk_tests.blood`, `platform/hold_tests.blood`, `regressions/t0026_swapped_folder_tests.blood`, `regressions/t0031_relative_open_tests.blood`, `regressions/t0045_run_tests.blood`, `regressions/t0047_state_after_preview_tests.blood`, `regressions/t0068_swapped_listing_tests.blood`, `regressions/t0077_removed_tests.blood` |
| `torn` | `platform/journal_tests.blood`, `regressions/t0042_journal_tests.blood`, `regressions/t0043_crash_tests.blood`, `regressions/t0052_killed_clean_tests.blood`, `regressions/t0053_journal_codes_tests.blood`, `regressions/t0054_sector_cuts_tests.blood`, `regressions/t0055_reset_tests.blood`, `regressions/t0059_full_ring_tests.blood`, `regressions/t0061_foreign_records_tests.blood`, `regressions/t0064_sequence_limit_tests.blood`, `regressions/t0065_old_damage_tests.blood`, `regressions/t0075_two_pages_tests.blood`, `regressions/t0078_silent_start_tests.blood` |
| `full` | `regressions/t0042_journal_tests.blood`, `regressions/t0048_run_journal_tests.blood`, `regressions/t0059_full_ring_tests.blood` |
| `second` | `platform/store_tests.blood`, `regressions/t0048_run_journal_tests.blood`, `regressions/t0066_damaged_running_tests.blood` |
| `grant` | `regressions/t0022_delete_needs_a_fresh_press_tests.blood`, `regressions/t0040_ticket_tests.blood`, `regressions/t0044_journal_reset_tests.blood` |
| `report` | `app/report_tests.blood`, `app/truth_tests.blood`, `regressions/t0017_skipped_cache_tests.blood`, `regressions/t0041_skips_shown_tests.blood` |
| `restore` | `platform/settings_gate_tests.blood`, `regressions/t0070_setting_table_tests.blood`, `regressions/t0071_setting_round_trip_tests.blood`, `regressions/t0072_setting_crash_tests.blood`, `regressions/t0073_setting_conflict_tests.blood`, `regressions/t0074_setting_records_tests.blood`, `regressions/t0079_silent_settings_tests.blood`, `regressions/t0080_settings_reset_tests.blood`, `regressions/t0081_give_up_one_tests.blood` |

The Windows assumptions table below uses the same test groups. Not yet present: the short-name root case of `names`; the parent-move and sibling-save case is in `regressions/t0026_swapped_folder_tests.blood`. There is no elevated-work test because v1 has no elevated code.

Showing one path twice is harmless as long as no other program puts an identical object back between the two steps: `erased_skip` proves that the second row finds an empty slot.

Three guards in the model are redundant, so no test can tell that they are there: the rule that refuses `managed` rows in `clear` (age already refuses them), the comparison of evidence in `facts` (`clear` already requires it to be good), and the refusal of a missing parent in `free` (`chain` already refuses it).

## Windows assumptions

Each test runs in an owned [fixture](testing.md#fixture-fence), with a case that must succeed and a list of files that must survive.

| ID | Assumption | Test |
| --- | --- | --- |
| W01 | Root, volume and protection facts are correct | `roots` swaps root IDs and overlaps sync folders in both directions. Remote and SUBST cases are **fake adapter answers**: never create a drive mapping or touch the network |
| W02 | Relative opens bind each child to its pinned parent | `names` injects short names and case twins. A parent cannot be moved out while a sibling save by rename works (t0026) |
| W03 | Link and recall flags are reliable before entering | `junction` swaps each component, also after the scan, and injects each cloud attribute and unknown tags. Zero opens below and zero reads |
| W04 | ID and metadata tell objects apart | `identity` replaces a file with one of the same size, and injects a reused ID with new times |
| W05 | Links, streams and children are fully reported | `shape` adds a hard link, a stream and a late child, and truncates stream data. Error 38 means "no stream" on a folder only (`platform/stream_tests.blood`) |
| W06 | Times and clock conversion are correct | `times` moves each of the three times around 604,800 seconds, and injects missing, future, rollback and jump |
| W07 | Exclusive opens exclude readers, working directories, running programs and loaded DLLs. They do **not** reveal a file mapped read-only and then closed: an accepted risk | `sharing` holds a reader, a mapped view, a working directory, and a running program or DLL (t0027) |
| W09 | Deletion acts on the verified handle only | `dispose` records handle IDs and tries read-only, denied and newly filled targets. No retry |
| W10 | The journal survives a crash | `torn` stops the worker at each write, flush and deletion, and corrupts the tail |
| W11 | One consent starts one run | `grant` races two consumers, expires the preview and changes the selection |
| W12 | Setting records are genuine and writes are conditional | `restore` uses a fake store with conflicts and damaged records, and a record file that fails the journal's checks |

W08 (isolation from weaker programs) and W13 (Windows handlers) belong to `docs/advanced.md`. IDs are not reused.

## Limits that remain

- An object replaced by one with the same ID and data, or a change undone before anyone looks, is invisible. Equality never covers file content.
- The allowlist is fixed for the whole modelled run. A root redirected midway is caught only by its ID.
- Deletion is a request to Windows. The model never claims that space was freed.

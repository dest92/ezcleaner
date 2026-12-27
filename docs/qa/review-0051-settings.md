# Review 0051: Settings store lazy creation (`Store.Settings`)

Verdict: PASS
Reviewed-Commit: 79b75748ce0fbcadf2c8ad0c2fa7b11c6e6f645d

Scope: `git diff 23d242a 79b75748ce0fbcadf2c8ad0c2fa7b11c6e6f645d` on `feat/settings` (`docs/safety.md`, `docs/settings.md`, `platform/gate_tests.blood`, `platform/native/journal.c`, `platform/store.blood`, `platform/store_gap_tests.blood`, `regressions/t0082_settings_file_tests.blood`). Audited and tested in an isolated scratch export (`F:/Trabajo/ezcleaner/.worktrees/_scratch/prover`, removed at the end); all real-store runs used `std.r#test.TempDir` only; no worktree or machine setting changed, and both locks (`SETTINGS_UNLOCKED = false`, `RELEASED = false`) stayed `false` everywhere.

## Checklist Verification

1. **Reading, `recover()`, and refused changes leave no file and no folder; nothing bad is treated as "missing":** **PASS**
   - `Store.Settings(local)` calls `look_once(local)` -> `hold_with(local, SETTINGS_FILE, EXISTING, ...)`, opening both `ezcleaner` and `settings` with `FILE_OPEN` (`EXISTING = 1`). Only `-2` (`ERROR_FILE_NOT_FOUND` from `STATUS_OBJECT_NAME_NOT_FOUND`) when `how == EXISTING` returns `0` (`load()` returns `[]`).
   - Verified across all 9 required refusal cases (via `t0082`, `store_gap_tests.blood`, and live review probes in `TempDir`):
     - Links, dangling links, and junctions (at folder or file, before look, after look, and converted in place between opens): `FILE_OPEN_REPARSE_POINT` opens the reparse point itself (`direct`/`ours` rejects) or returns `-5`/`-267` — never `-2`.
     - Another owner: `STATUS_ACCESS_DENIED` (`-5`) or `owned(h)` rejects — never `-2`.
     - Second stream (`settings:more`), hardlink (`second name`), compressed, read-only: rejected by `ours(h)` or `-5` (`t0082`).
     - Folder at `settings` / file at `ezcleaner`: `-5` / `-267` (`t0082`).
     - Delete-pending file (`STATUS_DELETE_PENDING`): live-probed with a child process holding `FileDispositionInfo` delete-on-close (`probe_extra_bad_cases`) -> `Stop.Journal`, never `-2`.
     - Denied open (`icacls /deny` on `settings` and on `ezcleaner`, plus `read only` and sharing violation): live-probed (`probe_extra_bad_cases`) -> `Stop.Journal` (or `Stop.Running` for `-32`), never `-2`.
     - Name in another case (`Settings` in `t0082`, and `EZCLEANER` both empty and with `settings` in `probe_extra_bad_cases`): opened via `OBJ_CASE_INSENSITIVE` and rejected by exact case-sensitive `real_path(h) == path` -> `Stop.Journal`, never `-2`.
   - `tweak_status`, `recover()`, locked/elevated refusals, `undo`/`forget_setting`/`SettingsReset.damaged` on a missing file, and immediate layer close leave neither file nor folder (`t0082`, `probe_put_lifecycle`).

2. **First `put`, failure after create, and handle lifecycle:** **PASS**
   - First `put` when `held == 0` calls `hold_with(local, SETTINGS_FILE, NEW, ...)`: opens/creates `ezcleaner` with `EITHER` (`FILE_OPEN_IF`), verifies `direct`, then creates `settings` with `NEW` (`FILE_CREATE`), verifies `ours`, stores the handle in `held`, and holds it exclusively (`share = 0`) until `defer let_go(move held)` closes it.
   - If any file (empty, short, full, or spoiled) appeared between look and first `put`, `FILE_CREATE` refuses (`STATUS_OBJECT_NAME_COLLISION`), leaving that file untouched (`t0082`).
   - If `Store.Win` (journal) creates `ezcleaner\journal` between `Store.Settings` look and first settings `put`, `EITHER` opens the existing verified `ezcleaner` folder and `NEW` creates `settings` cleanly without touching `journal` (`probe_put_lifecycle`).
   - Failure right after creating: if `ours(h)` fails inside `hold_with`, `errdefer close_handle(h)` closes `h` and `held` stays `0`; if `put_file` fails after `hold_with` succeeds (e.g. out-of-bounds `put(5_000, [1])` in `probe_put_lifecycle`), `h` is in `held` and closed by `defer let_go` (no leak), leaving an empty `0`-byte file that reads as `[]` (`Off`, nothing changed) on the next start; any partial write (`> 0` bytes) reads as `Damaged` or `Why.Record`.
   - `put` without prior `load`, two sequential `put`s, `flush` without a file (`Lost`), and immediate close all verified with no leaked or wrong handle (`t0082`, `probe_put_lifecycle`, `M3`, `M4`).

3. **Journal unchanged:** **PASS**
   - `Store.Win(local)` calls `hold(local, JOURNAL_FILE)` -> `hold_with(local, JOURNAL_FILE, EITHER, ...)` — same `FILE_OPEN_IF` mode for both folder and `journal`, same `direct`/`ours`/`share = 0` checks, and `how == EXISTING` branches are never entered (`M9` KILLED).

4. **`platform/native/journal.c`:** **PASS**
   - Guard `how < FILE_OPEN || how > FILE_OPEN_IF` permits only `FILE_OPEN` (1), `FILE_CREATE` (2), and `FILE_OPEN_IF` (3); `FILE_SUPERSEDE` (0), `FILE_OVERWRITE` (4), and `FILE_OVERWRITE_IF` (5) are all rejected, and `platform/gate_tests.blood` enforces both the guard and the banned-token list (`M10`, `M11` KILLED).

5. **Docs, gates, and mutants:** **PASS**
   - `docs/safety.md:93` and `docs/settings.md:24` accurately state that looking creates neither file nor folder, the first change creates the file after lock and elevation checks, and a file appearing meanwhile refuses the change and stays untouched.
   - `just check-all` (run once in scratch export via `heavy.sh`): **PASS** (exit `0`; `blood check`, `blood lint`, `blood test` `439 passed, 0 failed`, `formal/gate` `4 passed, 0 failed`, all `ezt.exe` gates OK; `SETTINGS_UNLOCKED = false`, `RELEASED = false`).
   - 12 mutants of our own in the changed lines of `platform/store.blood` and `platform/native/journal.c` (none touching either lock): **12/12 KILLED**.

## Notes

- **N1 (`Store.Settings.flush()` without a file):** `platform/store.blood:60` calls `sync(0)` (`FlushFileBuffers(NULL)`), which cleanly fails with `ERROR_INVALID_HANDLE` -> `Lost` without touching or leaking anything; an explicit `if h == 0 { fail Lost {} }` guard before `sync(h)` would avoid the null-handle Win32 call.
- **N2 (`Store.Settings.put()` bounds check order):** `platform/store.blood:55-59` creates the `0`-byte file before `put_file` validates `at > limit || bytes.len() > limit - at`. Product callers (`records.blood`) never pass out-of-bounds offsets, and an empty file is cleanly closed and read as `Off` on the next start; checking bounds before `hold_with` would avoid creating even a `0`-byte file on an invalid `put`.
- **N3 (Extra refusal cases):** `t0082` tests file-name case mismatch (`Settings`), read-only, junctions, hardlinks, streams, and compressed files; `EZCLEANER` (folder case mismatch), explicit ACL deny, and `STATUS_DELETE_PENDING` are not in `t0082` (all three were live-verified in our review probes and refused with `Stop.Journal`).

## Mutant Table (12/12 KILLED)

| ID | File | Mutation | Result | Caught By |
| --- | --- | --- | --- | --- |
| M1 | `platform/store.blood` | `look_once`: `EITHER` instead of `EXISTING` (creates file on look) | KILLED | `t0082` (file appearing after look, bad-place refusal) |
| M2 | `platform/store.blood` | `Store.Settings.put`: `EITHER` instead of `NEW` (overwrites file appearing after look) | KILLED | `t0082` (file appearing after look) |
| M3 | `platform/store.blood` | `Store.Settings.put`: do not store created handle `h` in `held` | KILLED | `t0082` (first change makes and holds file) |
| M4 | `platform/store.blood` | `let_go`: drop `close_handle(h)` (handle leak on close) | KILLED | `t0082` (first change makes and holds file) |
| M5 | `platform/store.blood` | `hold_with`: open `ezcleaner` with `EITHER` even when `how == EXISTING` | KILLED | `t0082` (reading leaves no file and no folder) |
| M6 | `platform/store.blood` | `hold_with`: treat any `folder < 0` error as missing (`return 0`) | KILLED | `t0082` (bad-place refusal) |
| M7 | `platform/store.blood` | `hold_with`: treat any `h < 0` error as missing (`return 0`) | KILLED | `t0082` (first change holds file, bad-place refusal) |
| M8 | `platform/store.blood` | `Store.Settings.load`: call `load_file(0)` instead of returning `[]` when `h == 0` | KILLED | `t0082` (file appearing after look, bad-place refusal) |
| M9 | `platform/store.blood` | `hold` (journal): `EXISTING` instead of `EITHER` | KILLED | `platform/store_tests.blood` |
| M10 | `platform/native/journal.c` | Allow `how <= FILE_OVERWRITE_IF` | KILLED | `platform/gate_tests.blood:155` |
| M11 | `platform/native/journal.c` | Allow `how >= FILE_SUPERSEDE` | KILLED | `platform/gate_tests.blood:155` |
| M12 | `platform/store.blood` | `hold_with`: skip `direct(folder, dir)` check | KILLED | `platform/store_tests.blood:98` |

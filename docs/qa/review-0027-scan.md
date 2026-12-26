# Review 0027: Read-only scan recheck

Verdict: PASS
Reviewed-Commit: fdd55954854311560227b71d4314463e06823923

2026-12-26. Rechecked branch `feat/scan` (`fdd55954854311560227b71d4314463e06823923`, diff from `f6342dea5b6e8c11e87d333db9c47aa2a86232f5`) against `docs/safety.md` and `docs/architecture.md` on `main` (`1d52b32`) and review 0016. All work ran in a scratch export with `--db` on `F:`; nothing was modified in `.worktrees/scan`, deleted, elevated, or written to user folders or the registry. F1–F7 and all four review-0014 scan items are closed, `platform/native/open.c` is strictly read-only and sound, all 6 previously surviving mutants and 11 of 12 new mutants are killed, and the live read-only check resolves OneDrive cleanly.

## 1. Closure of F1–F7

- **F1 (`platform/folders.blood`, `folders_tests.blood`, `t0030`):** Verified all nine `folder_id` byte arrays directly against Windows SDK `10.0.26100.0\um\KnownFolders.h` (`LocalAppData`, `RoamingAppData`, `Documents`, `Desktop`, `Pictures`, `Music`, `Videos`, `Downloads`, `SkyDrive`): 9/9 exact match. `absent(hr, id)` now requires `registered(id)` (`HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{GUID}`), failing closed on any unknown GUID or registry error (`N01` killed). Confirmed live on host: `ONEDRIVE_OK=true`.
- **F2 (`platform/disk.blood`, `platform/handles.blood`, `platform/native/open.c`, `t0031`):** All reads below a volume root go through `ez_open_at` relative to an open parent handle; `open_root` descends component by component checking listed spelling and 128-bit file ID (`N06` killed); `open_dir` rejects non-bare and read-only directories (`N03` killed); `plain` checks `0x400 | ODD_BITS` (`N04` killed), read-only, single link, `DeletePending`/`Directory`, and `only_data`; `attributes` decodes all 4 bytes via `le(..., 0, 4)`; `ODD_BITS` includes `PINNED` (`0x8_0000`) and `UNPINNED` (`0x10_0000`).
- **F3 (`platform/machine.blood`, `platform/machine_win.blood`, `platform/scan.blood`, `t0032`):** `decoded_target` uses `utf16_to_utf8_strict` (malformed UTF-16 yields `.Doubtful("")`); non-Temp categories check `doubtful(pending, path)`; `real_target` maps `Fault.Refused` to `.Some(.Doubtful(""))`; `after_marks` requires at least one digit after `*` and `pending_target` requires an ASCII drive letter and rejects `.`/`..` (`N08` killed).
- **F4 (`platform/handles.blood`, `platform/win.blood`, `platform/machine_win.blood`, `t0033`):** `drive_form` enforces `len >= 7`, strict UTF-16, and `\\?\X:\` with an ASCII letter (`N09` killed), preventing `real.len() - 1` underflow and UNC/Volume splitting in `lineage`; `Kernel32.info` uses 8-byte-aligned `[u64]` buffers throughout; `@repr(C) struct Dword { value: u32 }` replaces `Cell` on all 32-bit `LPDWORD` out-parameters.
- **F5 (`t0034`):** All six previously surviving mutants (`M01`, `M10`, `M12`, `M14`, `M17`, `M18`) are now killed.
- **F6 (`platform/walk.blood`, `core/total.blood`, `t0035`):** `Total.disqualify` counts a disqualified empty directory as 1 skipped item; Temp progress (`walk.seen`) updates only after a group finishes untainted; `count` skips `Disk.plain` once a Temp group is already tainted.
- **F7 (`platform/package.blood`, `platform/folders.blood`, `core/names.blood`, `platform/listing.blood`, `platform/clock.blood`, `t0036`):** `.Env` removed from production `caps` (now `caps: [.Fs, .Clock]`); `folders.blood` checks `out.value != 0` and rejects truncated `lstrcpynW` buffers via `whole` (`N12` killed); `core/names.blood` rejects `0x7F`, `CONIN$` and `CONOUT$`; `unix_s` rounds `FILETIME` up (ceiling, rejecting negative `i64`); read-only directories map to `.ReadOnly` (`N10` killed); `refuse_elevated` checks `TokenElevation` (S01, failing closed on `Unreadable`).

## 2. Audit of `platform/native/open.c` and handle ownership

- **Read-only boundary:** `access` is `FILE_READ_ATTRIBUTES | SYNCHRONIZE` (plus `FILE_LIST_DIRECTORY` when `!file`); `ShareAccess` is `FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE`; `CreateDisposition` is `FILE_OPEN`; `CreateOptions` is `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL | FILE_SYNCHRONOUS_IO_NONALERT` (plus `FILE_NON_DIRECTORY_FILE` when `file`). No caller can request write, delete, create, or link-following (`N02` killed). Pinned by `platform/gate_tests.blood`.
- **Lengths & `OBJECT_ATTRIBUTES`:** Rejects `parent == 0 || parent == -1 || units == 0 || units > 255` and any `L'\\'` or `0` in `name[0..units]`; `text.Length = text.MaximumLength = (USHORT)(units * 2)` cannot overflow (`<= 510`); `Attributes = 0` (exact match, no `OBJ_CASE_INSENSITIVE`), `RootDirectory = parent`, `SecurityDescriptor = NULL`.
- **Status codes & handle ownership:** `status < 0` returns `-(int64_t)RtlNtStatusToDosError(status)` (always `< 0`, no handle allocated); `status >= 0` returns the kernel handle closed by callers via `defer`/`errdefer`/`Disk.close`. Probed Blood 0.0.23 `errdefer` on a reassigned `Dir` struct (`errdefer closed.push(at.handle)`): confirmed dynamic evaluation on error exit (closes the current handle `200`, never double-closing `100` or leaking `200`).

## 3. Review 0014 scan items

- **One clock sample (`platform/clock.blood`, `platform/scan.blood:52-67`, `t0037`):** One `sample()` at scan start supplies `now_s` for all age checks; `steady(start, sample()?)` runs at scan end and fails with `Blocked.Clock` on >1 s drift or backward movement (`N07` killed); 3-attempt 100 ms sample retry tested.
- **`.` / `..` in pending entries (`platform/machine.blood:42`, `t0032`):** Any `.` or `..` component returns `.Doubtful("")` (`N08` killed).
- **Thumbnails per file (`platform/scan.blood:161-170`, `t0032`):** `restart_hits` defers non-recursive categories to `restart_hits_entry`, skipping only affected matching thumbnail files while leaving sibling thumbnails eligible.
- **Read-only directories (`platform/listing.blood:26`, `platform/disk.blood:49`, `t0036`):** Read-only directories classify as `.ReadOnly`, are never entered, and taint their Temp group (`N03` and `N10` killed); read-only category roots still open via `open_listed` (`bare_directory_attributes`).

## 4. Mutations (17/18 killed; 6/6 review-0016 survivors killed)

Ran with `BLOOD_NO_VERDICT_CACHE=1 blood test` in a clean scratch export via `heavy.sh`:

| ID | Mutated guard | Result |
| --- | --- | --- |
| M01 | `core/policy.blood`: drop `f.confirmed` in `allow` | Killed (100/101) |
| M10 | `platform/disk.blood`: drop `real_path(dir.handle)? != dir.path` in `list` | Killed (100/101) |
| M12 | `platform/disk.blood`: drop `Volumes.fixed_ntfs` in `open_root` | Killed (100/101) |
| M14 | `platform/walk.blood`: drop nested `twin(names, e.name)` in `enter` | Killed (100/101) |
| M17 | `platform/roots.blood`: drop `KF_DEFAULT` agreement in `base` | Killed (100/101) |
| M18 | `platform/roots.blood`: drop token `profile` agreement in `base` | Killed (100/101) |
| N01 | `platform/folders.blood`: drop `&& registered(id)` in `absent` | Killed (100/101) |
| N02 | `platform/native/open.c`: drop `FILE_OPEN_REPARSE_POINT` in `ez_open_at` | Killed (99/101) |
| N03 | `platform/disk.blood`: drop `attrs & 0x1 != 0` in `open_dir` | Killed (100/101) |
| N04 | `platform/disk.blood`: drop `attrs & (0x400 \| ODD_BITS)` in `plain` | Killed (100/101) |
| N05 | `platform/disk.blood`: drop `le(data, 20, 2) != 0` in `plain` | **Survived** (see note) |
| N06 | `platform/disk.blood`: drop 128-bit ID check in `open_listed` | Killed (100/101) |
| N07 | `platform/scan.blood`: drop `steady(start, sample()?)` at scan end | Killed (100/101) |
| N08 | `platform/machine.blood`: drop `.` / `..` check in `pending_target` | Killed (100/101) |
| N09 | `platform/handles.blood`: drop `\\?\` prefix check in `drive_form` | Killed (100/101) |
| N10 | `platform/listing.blood`: put `.Dir` before `.ReadOnly` in `shape_of` | Killed (99/101) |
| N11 | `platform/disk.blood`: drop `no_streams` in `list` | Killed (100/101) |
| N12 | `platform/folders.blood`: drop truncation check in `whole` | Killed (100/101) |

## 5. Read-only guarantee and single host probe

- Production `core/` and `platform/` import only the 24 read-only symbols pinned in `platform/package.blood` and `platform/gate_tests.blood` (`caps: [.Fs, .Clock]`, no delete, write, attribute change, or process start).
- `blood check`, `blood lint` (0 findings), `blood test` (`101/101` passed), and `python scripts/tests/test_integrate.py` (`11/11` OK) all exited 0 via `heavy.sh`.
- Single read-only scan on this Windows 11 build 26100 x64 host (`ONEDRIVE_OK=true`, `cancelled=false`, `skips=7711`; totals only):

| Category | Eligible files | Eligible dirs | Eligible bytes | Links | Skips (by reason) |
| --- | --- | --- | --- | --- | --- |
| Temp | 0 | 0 | 0 | 1 | Unsafe: 21, Recent: 43,591, Denied: 2,022, Clock: 4 |
| Browser | 529 | 0 | 254,075,633 | 0 | Active: 1 |
| App | 0 | 0 | 0 | 0 | Active: 1 |
| Shader | 144 | 0 | 24,213,407,336 | 0 | 0 |
| Thumbnails | 15 | 0 | 118,722,080 | 0 | 0 |
| Nuget | 0 | 0 | 0 | 0 | 0 |

## Notes (not blocking)

- **N05 (`platform/disk.blood:68`):** Dropping `le(data, 20, 2) != 0` (`DeletePending` / `Directory`) in `Disk.Win.plain` survived because `ez_open_at(..., file=1)` already passes `FILE_NON_DIRECTORY_FILE` (byte 21 is always 0) and `NtCreateFile` already rejects already-delete-pending files with `STATUS_DELETE_PENDING`. Retaining the check is good belt-and-suspenders defense for a mid-call delete-pending race.
- **`platform/native/open.c`:** Adding `name == NULL` and `name[i] == L':'` checks would make `ez_open_at` self-defending against raw C callers (current Blood callers always pass valid non-null slices checked by `core.name_ok`).
- **SUBST root ordering (`platform/disk.blood:29-43`):** `Disk.Win.open_root` does not call `real_path` itself; a SUBST drive passes `open_root` and is then rejected on `Disk.Win.list` as `.Changed` before any entry is read or counted. Calling `real_path` inside `open_root` would reject it earlier as `.Unsafe`.

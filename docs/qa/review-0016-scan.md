# Review 0016: Read-only scan

Verdict: FAIL
Reviewed-Commit: f6342dea5b6e8c11e87d333db9c47aa2a86232f5

Reviewed branch `feat/scan` (`f6342dea5b6e8c11e87d333db9c47aa2a86232f5`) against `docs/safety.md` and `docs/architecture.md` on `docs/safety` (`4fecbec1fe9f7d1c5d89f5e234b14dcfe27167a1`). Because `.worktrees/scan` is outside this session's writable worktrees (and listed as `prunable`), all inspection, tests, formal checks, mutations, and the single read-only scan probe ran in clean scratch exports; per brief, this report is saved at `F:/Trabajo/ezcleaner/.worktrees/_briefs/review-0016-scan.md` (intended destination `docs/qa/review-0016-scan.md`). Nothing was written to user folders, deleted, elevated, or written to the registry.

## Findings

### F1 [blocker] `platform/folders.blood:19` — wrong `OneDrive` (`FOLDERID_SkyDrive`) GUID silently disables OneDrive protection

- **Evidence:** Windows SDK `KnownFolders.h` defines `FOLDERID_SkyDrive` as `{A52BBA46-E9E1-435F-B3D9-28DAA648C0F6}`, whose little-endian memory bytes start with `0x46, 0xBA, 0x2B, 0xA5`. `platform/folders.blood:19` instead encodes `0x52, 0x6B, 0xBA, 0xA4` (`0xA4BA6B52`, a nonexistent GUID). `SHGetKnownFolderPath` always returns `0x80070002` (`ERROR_FILE_NOT_FOUND` -> `NoFolder { missing: true }`), which `platform/roots.blood:52` explicitly ignores for `.OneDrive`. Confirmed live in the read-only probe (`OneDrive known_folder lookup: MISSING_ERROR`). Any OneDrive overlap not duplicated in `SyncRootManager` is silently missed (violates S03 / Roots rule 4).
- **Fix:** Change the first four bytes of `.OneDrive` in `platform/folders.blood:19` to `0x46, 0xBA, 0x2B, 0xA5`. Add a test asserting all 9 `folder_id` byte arrays against their canonical Microsoft GUIDs.

### F2 [blocker] `platform/disk.blood:30-56,96` & `platform/listing.blood:21-28` — `plain` TOCTOU/link bypass, non-component root verification, truncated `FileAttributes`, and missing cloud flags

- **Evidence:**
  1. `Disk.Win.plain(file)` (`disk.blood:46-56`) opens `\\?\${file}` by full string path without checking `real_path(h)? == file`, without checking `FileAttributeTagInfo` (`shape_of`), and without checking `FileStandardInfo.DeletePending` (byte 20) or `Directory` (byte 21). If a parent directory is swapped for a junction between `list` and `plain`, `FILE_FLAG_OPEN_REPARSE_POINT` applies only to the leaf, so `plain` follows the junction outside the root. If the leaf is swapped for a symlink or cloud placeholder with `NumberOfLinks == 1` and `::$DATA`, `plain` accepts it.
  2. `Disk.Win.resolve(root)` (`disk.blood:30-37`) opens `\\?\${root}` in one call instead of opening each component without following links and matching its file ID in the parent's listing (`docs/safety.md`, Roots rule 2). An intermediate reparse point or cloud placeholder is traversed by the kernel before `GetFinalPathNameByHandleW` runs.
  3. `open_dir` (`disk.blood:96`) drops the top byte of `FileAttributes` (`tag[3] << 24` omitted, instead of `le(tag.view_of(), 0, 4).to_u32()`).
  4. `shape_of` (`listing.blood:21-28`) checks `0x400`, `0x40`, `0x1000`, `0x4_0000`, and `0x40_0000`, but does not reject `FILE_ATTRIBUTE_PINNED` (`0x0008_0000`) or `FILE_ATTRIBUTE_UNPINNED` (`0x0010_0000`) ("offline, recall or other cloud entry").
- **Fix:** In `Disk.Win.plain`, require `real_path(h)? == file`, `FileAttributeTagInfo` matching `.File`, and `data[20] == 0 && data[21] == 0`. In `Disk.Win.resolve`, verify each component from the volume root without following links and match its file ID against the parent listing. Decode all 4 bytes of `FileAttributes` (and `ReparseTag`) in `open_dir` via `le(...)`, and classify `0x0008_0000 | 0x0010_0000` as `.Odd` in `shape_of`.

### F3 [major] `platform/machine.blood:30-68`, `platform/scan.blood:153-155`, `platform/machine_win.blood:105-113` — pending restart edge cases that fail open

- **Evidence:**
  1. `pending_targets` (`machine.blood:63`) uses `utf16_to_utf8_lossy`. An unpaired UTF-16 surrogate in `PendingFileRenameOperations` becomes `U+FFFD`, which `core.name_ok` accepts, producing `.Literal` instead of `.Doubtful("")` and failing to disqualify `Temp`.
  2. For non-Temp categories (`Browser`, `App`, `Shader`, `Thumbnails`, `Nuget`), `restart_hits` (`scan.blood:154`) calls only `touched()`, ignoring all `.Doubtful` entries even when `known` literally overlaps the cache root. A pending entry with a trailing backslash (`\??\C:\Users\<user>\AppData\Local\D3DSCache\`), a short name inside a cache (`...\D3DSCache\a~1.bin`), or a trailing dot (`...\Cache_Data\x.`) becomes `.Doubtful(known)` and is silently ignored for that cache!
  3. `final_path` (`machine_win.blood:105-113`) collapses `Fault.Refused` (`Denied`/`Busy`) to `.None`, so an existing pending entry behind a junction that cannot be opened fails open instead of emitting `.Doubtful("")`.
  4. `after_marks` (`machine.blood:45-52`) accepts `*` with zero digits (`*\??\...`), and `pending_target` does not check that `p.byte(0)` is an ASCII drive letter.
- **Fix:** Use `utf16_to_utf8_strict` in `pending_targets` (emitting `.Doubtful("")` on `Malformed`). In `restart_hits`, treat non-empty `.Doubtful { known }` overlapping `path` as a hit for non-Temp categories too. In `Machine.Win.pending`, emit `.Doubtful("")` when `final_path` fails with `Fault.Refused`. Require ≥1 digit after `*` and an ASCII letter drive in `pending_target`.

### F4 [major] `platform/disk.blood:101-109`, `platform/machine_win.blood:43-58`, `platform/win.blood:4-48` — `u64` underflow trap, unverified `\\?\` prefix, FFI alignment, and `LPDWORD` vs `u64` `Cell`

- **Evidence:**
  1. `real_path` (`disk.blood:104`) checks `n < 4`, allowing `n == 4` (`""`, length `0`), which causes `let at = real.len() - 1` in `lineage` (`machine_win.blood:50`) to underflow `u64` and trap. `real_path` also slices `buf[4..n]` without checking that `buf[0..4]` is `\\?\`.
  2. If a local personal folder is a junction to a UNC share (`\\server\share`) or drive-less volume mount (`\\?\Volume{...}`), `lineage` follows it after `on_local_drive(dir)` passes, and the parent walk splits `UNC\...` / `Volume{...}` (attempting `"UN\\"` when `at == 2`).
  3. `GetFileInformationByHandleEx` buffers (`disk.blood:52,60,71,94,119`, `machine_win.blood:122`) use `Vec<u8>` (1-byte type alignment), while `FileStreamInfo` and `FileIdExtdDirectoryInfo` require 8-byte alignment (`docs/architecture.md:107`: error 998 when unaligned).
  4. `RegGetValueW`, `RegEnumKeyExW`, `RegEnumValueW`, and `GetUserProfileDirectoryW` (`win.blood:31-48`) pass 8-byte `mut Cell` (`u64`) for 4-byte `LPDWORD` out-parameters, relying on x64 little-endian layout and zero-initialized high 32 bits.
- **Fix:** In `real_path`, verify `n >= 7`, `buf[0..4] == "\\\\?\\"`, and drive prefix `X:\` before slicing (and guard `real.len() >= 3` in `lineage`). Use an 8-byte-aligned backing buffer (`Vec<u64>` or `@repr(C)` struct) for `GetFileInformationByHandleEx`, and introduce a 4-byte `@repr(C) struct Dword { pub value: u32 = 0 }` for `LPDWORD` parameters.

### F5 [major] Six safety mutants survive `blood test` (12 killed, 6 survived out of 18)

- **Evidence:** Running 18 guard-weakening mutants on a scratch copy with `BLOOD_NO_VERDICT_CACHE=1 blood test` killed 12 and left 6 survivors (all 72/72 tests passed):
  - `M01` (`core/policy.blood:28`): dropping `f.confirmed` in `allow` survived because `core/core_tests.blood` never calls `allow`.
  - `M10` (`platform/disk.blood:41`): dropping `if real_path(h)? != dir` in `Disk.Win.list` survived.
  - `M12` (`platform/disk.blood:35`): dropping `if !local_ntfs(h, real)` in `Disk.Win.resolve` survived.
  - `M14` (`platform/walk.blood:60`): dropping nested `twin(names, e.name)` in `walk_tree` survived (`t0019` only tests root-level twins in `scan_entries`).
  - `M17` (`platform/roots.blood:39`): dropping `want == std.text.lower(usual)` (`KF_DEFAULT` agreement) survived because `Folders.Fake` never diverges `usual` from `profile` independently.
  - `M18` (`platform/roots.blood:39`): dropping `want == std.text.lower(expected)` (token profile agreement) survived for the same reason.
- **Fix:** Add targeted tests for `core.allow` (or gate `formal/vectors_tests.blood` in `just check-all`), nested case twins in `walk_tree` (`t0019`), independent `KF_DEFAULT` vs `profile` mismatches in `roots_tests`, `Disk.Win.list` path/case mismatch, and non-NTFS / remote / SUBST rejection.

### F6 [minor] `platform/walk.blood:71-79,147-148` — Temp empty-dir skip count, progress over-reporting, and redundant `Disk.plain` calls on tainted groups

- **Evidence:**
  1. A recent or invalid-timestamp empty directory in `Temp` records a `Skip` entry via `walk.tainted`, but neither `visit`, `empty_dir`, nor `group.disqualify` increments `total.skipped(.Recent)` / `total.skipped(.Clock)` (0 files + 0 dirs).
  2. `count` increments `walk.seen.files` and `walk.seen.bytes` during a Temp group walk and never rolls them back when `group.disqualify` discards the group, so subsequent UI `Progress` events include disqualified Temp groups.
  3. Once `grouped && walk.tainted.is_some()`, `walk_tree` still executes `Disk.plain` (`CreateFileW` + 2 info queries) on every remaining old file in the already-disqualified group.
- **Fix:** Count disqualified empty directories in `total.skip`, commit Temp group counts to `walk.seen` only if untainted (or subtract on disqualify), and bypass `Disk.plain` once a Temp group is already tainted.

### F7 [minor] Contract and hygiene items (`package.blood`, `folders.blood`, `names.blood`, `listing.blood`, S01)

- `platform/package.blood:3` declares unused `.Env` in `caps: [.Fs, .Env, .Clock]` (no production file reads `std.sys.Env`, and `docs/safety.md` forbids reading environment variables; move `.Env` to `test_caps` if needed by `TempDir`).
- `platform/folders.blood:44` calls `lstrcpynW` without checking `out.value != 0` and silently truncates paths `>= 32_768` UTF-16 units.
- `core/names.blood:12` rejects `c < 0x20` but not ASCII `DEL` (`0x7F`); `device_name` omits `CONIN$`/`CONOUT$`.
- `platform/listing.blood:31-34` floors `FILETIME` to whole seconds (`filetime / 10_000_000`), which can round a file aged `604,799.5 s` up to `604,800 s` (`.Week`) or a file `0.5 s` in the future down to `now_s` (`.Recent`). Ceiling `FILETIME` (overflow-checked) makes sub-second rounding strictly conservative.
- `platform/listing.blood:26` maps an empty read-only directory (`0x11`) to `.Dir`, so `empty_dir` counts it even though `FileDispositionInfo` fails with `ERROR_ACCESS_DENIED (5)`.
- `platform/scan.blood` does not yet check `TokenElevation` (S01 / `Blocked.Elevated`); required before shipping v1.

---

## Detailed Checklist Against Review Brief

### 1. Read-only guarantee and Win32 imports / flags
- **No production mutating calls:** All 21 symbols in `platform/package.blood` and `platform/win.blood` are strictly read-only. No delete, move, write, truncate, attribute change, or process-start API exists in production `core/` or `platform/`. `platform/gate_tests.blood` pins the symbol allowlist and all 3 `CreateFileW` call sites (`LIST_ACCESS = 1`, `ATTRIBUTES = 0x80`, `ID_ACCESS = 0x80`, `SHARE_ALL = 7`, `OPEN_EXISTING = 3`, `OPEN_FLAGS = 0x0230_0000 = BACKUP_SEMANTICS | OPEN_REPARSE_POINT | OPEN_NO_RECALL`, `ID_FLAGS = 0x0210_0000 = BACKUP_SEMANTICS | OPEN_NO_RECALL`). `SHGetKnownFolderPath` uses `KF_CURRENT = 0x4000` (`KF_FLAG_DONT_VERIFY`) and `KF_DEFAULT = 0x4600` (`DONT_VERIFY | DEFAULT_PATH | NOT_PARENT_RELATIVE`, never `CREATE`/`INIT`). `OpenProcessToken` uses `TOKEN_QUERY = 8`; `RegOpenKeyExW` uses `KEY_READ | KEY_WOW64_64KEY = 0x20119`; `RegGetValueW` uses `RRF_SUBKEY_WOW6464KEY | RRF_RT_REG_MULTI_SZ = 0x10020`.
- **Minor capability hygiene:** `.Env` in `platform/package.blood` `caps` is unused in production (F7).

### 2. Under-reporting audit
- **Links / junctions / placeholders:** Enumerated links are not entered (`shape_of` + `judge`); junctions under a root taint their Temp group (`t0021`). Gaps: `Disk.Win.plain` lacks `real_path` and `FileAttributeTagInfo` checks, `resolve` does not walk components, and `PINNED`/`UNPINNED` cloud attributes are unchecked (F2).
- **Case twins:** Checked in `scan_entries` and `walk_tree` via `lower_names`/`twin`; root-level tested (`t0019`), nested-level untested (F5 `M14`).
- **Short names:** `FileIdExtdDirectoryInfo` returns long names only; `Disk.Win.resolve` rejects short-name roots via `real_path` comparison; pending short names (`~`) skip Temp, **but** fail to skip non-Temp cache folders (F3).
- **Future / missing times & change time:** `core.age` rejects `0` and `> now_s` across all three times (`CreationTime` offset 8, `LastWriteTime` offset 24, `ChangeTime` offset 32); minor sub-second floor bias in `unix_s` (F7).
- **Hidden groups:** `FileIdExtdDirectoryInfo` and `shape_of` include hidden/system files and folders, so hidden recent entries properly disqualify their Temp group.
- **Pending restarts:** Both `PendingFileRenameOperations` and `PendingFileRenameOperations2` are read by byte length; all observed prefixes (`\??\`, `!\??\`, `*N\??\`, `*N!\??\`) are parsed; odd string counts and unterminated `REG_MULTI_SZ` (missing trailing NUL or odd byte length) are handled safely (each non-empty string checked individually; unterminated tail emits `.Doubtful("")`). Gaps: lossy UTF-16 decoding, non-Temp ignoring `.Doubtful` with matching `known`, fail-open `final_path` on `Refused` (F3).
- **Running owners:** All 7 owners in `core/rules.blood` match `docs/safety.md`; `TH32CS_SNAPPROCESS` checks all sessions; unreadable process list skips all owned folders with `close = .None`.
- **Non-Default browser profiles:** `core/rules.blood` pins Chrome and Edge strictly to `User Data\Default\Cache\Cache_Data`; other profiles are never touched.
- **Long paths:** `\\?\` prefix and 32,768-`u16` buffers used throughout; verified >300-char test passes.
- **Trailing dots / spaces:** Rejected by `core/names.blood:9`.
- **OneDrive known folder:** Broken GUID silently disables OneDrive check (F1).

### 3. Overflow, handle leaks, FFI layouts, cancellation, churn, recursion
- **Overflow:** `core.plus` saturates cleanly; `real.len() - 1` in `machine_win.blood:50` can underflow when `real_path` returns `""` at `n == 4` (F4).
- **Handle leaks:** Every `CreateFileW`, `OpenProcessToken`, `CreateToolhelp32Snapshot`, `RegOpenKeyExW`, and `SHGetKnownFolderPath` allocation is paired with `defer`/`errdefer` close/free on all error paths.
- **FFI struct layouts:** Verified against Windows SDK `WinBase.h` — offsets for `FILE_ID_EXTD_DIR_INFO` (8, 24, 32, 40, 56, 60, 68, 88), `FILE_STANDARD_INFO` (16, size 24), `FILE_STREAM_INFO` (0, 4, 24), `FILE_ID_INFO` (0, 8, 16), `PROCESSENTRY32W` x64 (size 568, `szExeFile` at 44), and `HKEY_LOCAL_MACHINE` (`-2_147_483_646`) are exact. Alignment of `Vec<u8>` buffers and `Cell` vs `LPDWORD` size need hardening (F4).
- **Cancellation:** Checked before each root and directory; drops partial Temp groups; worker channel lifecycle tested.
- **Disk churn:** Vanished/junction-swapped directory during walk is caught by `Disk.Win.list`, and file rewrite keeps listed size; `Disk.Win.plain` is exposed to parent-junction / leaf-swap TOCTOU (F2).
- **Recursion:** `walk_tree` is iterative (`Vec` stacks), so no call-stack overflow; unbounded path queue depth is limited only by Windows max path length (32,767 UTF-16 units).

### 4. `core/policy.blood` vs contract and Lean formal check
- `core/policy.blood` matches `docs/architecture.md` (`4fecbec`) verbatim (`Kind`, `Age`, `Facts`, `eligible`, `allow`).
- Ran `python formal/check.py --core` from a scratch export of `docs/verification` (`65a1935`) with `feat/scan`'s `core/`: **PASSED** (exit 0; 13 Lean jobs, 20 axiom reports, vectors matched, VM `passed=3 skipped=0`, native `passed=3 skipped=0`).

### 5. Mutations (18 tested) and flakiness rerun
- `just check-all`: exit 0 (`blood check`, `blood lint`, `blood test` `passed=72`, `test_integrate.py` 11/11 OK).
- Flakiness rerun with `BLOOD_NO_VERDICT_CACHE=1 blood test` twice back-to-back: `executed=72 passed=72 failed=0` on both runs.

| ID | Mutated guard | Result |
| --- | --- | --- |
| M01 | `core/policy.blood`: drop `f.confirmed` in `allow` | **SURVIVED** (F5) |
| M02 | `core/entry.blood`: drop `changed_s == 0` check in `age` | Killed (71/72) |
| M03 | `core/entry.blood`: `WEEK_S - 1` (604,799 s counts as Week) | Killed (70/72) |
| M04 | `core/names.blood`: allow trailing `.` | Killed (66/72) |
| M05 | `core/names.blood`: allow `NUL` device | Killed (71/72) |
| M06 | `platform/listing.blood`: ignore `REPARSE_POINT` (`0x400`) | Killed (68/72) |
| M07 | `platform/listing.blood`: ignore `RECALL_ON_DATA_ACCESS` (`0x40_0000`) | Killed (71/72) |
| M08 | `platform/disk.blood`: ignore hard link count `!= 1` in `plain` | Killed (71/72) |
| M09 | `platform/disk.blood`: ignore `!only_data(h)` (ADS) in `plain` | Killed (71/72) |
| M10 | `platform/disk.blood`: drop `real_path(h)? != dir` in `list` | **SURVIVED** (F5) |
| M11 | `platform/disk.blood`: drop `real != root` in `resolve` | Killed (71/72) |
| M12 | `platform/disk.blood`: drop `local_ntfs` in `resolve` | **SURVIVED** (F5) |
| M13 | `platform/walk.blood`: drop root case-twin veto in `scan_entries` | Killed (71/72) |
| M14 | `platform/walk.blood`: drop nested case-twin veto in `walk_tree` | **SURVIVED** (F5) |
| M15 | `platform/scan.blood`: ignore unreadable pending list | Killed (71/72) |
| M16 | `platform/scan.blood`: ignore running owner in `open_owner` | Killed (70/72) |
| M17 | `platform/roots.blood`: drop `KF_DEFAULT` agreement in `base` | **SURVIVED** (F5) |
| M18 | `platform/roots.blood`: drop token `profile` agreement in `base` | **SURVIVED** (F5) |

### 6. Size and minimalism
- Every `.blood` file is under 300 lines (largest production file: `platform/scan.blood` at 202 lines; largest test file: `platform/scan_tests.blood` at 287 lines).
- Every production function is under 50 lines (largest: `scan_root` at 37 lines, `scan_category` and `walk_tree` at 34 lines).
- Code is clean and cohesive with no speculative abstractions (`platform/platform.blood:is_link` remains for bootstrap `t0000`).

### Single read-only scan probe (totals only, no paths or user names)
Ran once in a scratch copy against this Windows 11 x64 host (4.52 s including test build; `cancelled=false`, `skipped_entries=7700`; `OneDrive known_folder lookup: MISSING_ERROR`):

| Category | Eligible files | Eligible dirs | Eligible bytes | Links | Skips (by reason) |
| --- | --- | --- | --- | --- | --- |
| Temp | 0 | 0 | 0 | 3 | Unsafe: 21, Recent: 33,564, Denied: 1,793 |
| Browser | 529 | 0 | 254,075,633 | 0 | Active: 1 (`Edge`) |
| App | 0 | 0 | 0 | 0 | Active: 1 (`Discord`) |
| Shader | 130 | 0 | 24,197,665,232 | 0 | 0 |
| Thumbnails | 15 | 0 | 118,722,080 | 0 | 0 |
| Nuget | 0 | 0 | 0 | 0 | 0 |

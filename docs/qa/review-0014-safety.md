# Review 0014: Windows safety contract, v1

Verdict: FAIL
Reviewed-Commit: 4fecbec1fe9f7d1c5d89f5e234b14dcfe27167a1

The unelevated v1 scope is clean, matches `formal/Policy.lean`, removes all elevated work to `docs/advanced.md`, and closes B5 and most of B4 and the review-0010 table. It still fails on four blockers: two reproduced Windows 11 NTFS breaks in `Run` steps 1 and 4 (one deletes an object outside the allowlist; the other lets a running `.exe` or loaded `.dll` in Temp lose sibling files), a mid-scan clock-baseline gap that deletes brand-new Temp files, and three remaining two-people ambiguities that change what is deleted. All real folders and the registry were only read; every mutation probe ran inside a new temporary folder.

## Blockers

### B1 [criterion 1, 3] `safety.md:70,72-73`: Run step 4 (and step 1) omit `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL` — reproduced escape outside the allowlist

Step 3 specifies `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL` when pinning ancestors, but step 4 says only: *"Open the target relative to its parent with `FILE_READ_ATTRIBUTES | DELETE`, plus `FILE_LIST_DIRECTORY` for a directory, and no sharing."* Step 1 likewise opens every file and directory in a Temp group without naming `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL` or relative-to-parent opens.

**Reproduced on Windows 11 build 26100 NTFS (TempDir):**
1. Scan an empty directory `cache\d1`. Move `d1` to `docs\saved` on the same volume, restore its `FILE_BASIC_INFO` timestamps (`SetFileInformationByHandle(FileBasicInfo)` succeeded unelevated and restored `ChangeTime` identically: `idSame=True, setOk=True, restoredMatchesOrig=True`), and plant a junction `cache\d1 -> docs\saved`.
2. Execute steps 3–5 literally (step 4 with `CreateOptions = 0`): `NtCreateFile` on `"d1"` relative to the pinned `cache` handle returns `0x00000000` and **follows the junction** to `docs\saved`. Every step 4 check matches (`allMatch=True`), and `FileDispositionInfo` returns `0`: **`docs\saved` is deleted outside the allowlist** while the junction `cache\d1` remains intact.
3. Even without a move or restored `ChangeTime`, omitting `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL` in steps 1 and 4 follows any swapped symlink/junction (taking an exclusive `DELETE` open on an external target) and triggers cloud download on a dehydrated placeholder, violating S05.
4. Also checked in-place `FSCTL_SET_REPARSE_POINT` on an existing parent directory: it preserves the 128-bit file ID (`idSame=True`), and step 3 checks only ancestor `name, volume and 128-bit ID` (not attributes). For a junction, the subsequent child open returned `STATUS_REPARSE_POINT_NOT_RESOLVED (0xC0000280)`, so junctions failed closed, but step 3 should still verify ancestor attributes (not a reparse point or cloud flag) against non-junction cloud reparse tags.

**Fix.** Require `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL` (plus `FILE_DIRECTORY_FILE` / `FILE_NON_DIRECTORY_FILE` matching the scanned type) in step 4 and step 1 (opened relative to each parent, post-order so our own directory handle does not fail the test), and verify ancestor attributes in step 3. **Eval t0026 (S05/S09):** move a scanned empty directory out, restore its times, plant a junction at its old name, and run steps 3–5; zero dispositions outside the root and the junction is skipped.

### B2 [criterion 1, review-0010 contention] `safety.md:70`, `architecture.md:104`: Step 1 (`DELETE`, no sharing) misses running executables, loaded DLLs and mapped views in Temp groups

Step 1 tests contention in a Temp group by opening every file and directory *"for `DELETE` with no sharing, and close it."* On Windows, process creation and `LoadLibraryW` map a `SEC_IMAGE` section and close the file handle; `CreateFileMappingW(PAGE_READONLY)` + `MapViewOfFile` + `CloseHandle` leaves only a data section reference. Neither holds an active file handle for `IoCheckShareAccess`.

**Reproduced on Windows 11 build 26100 NTFS (TempDir):**

| Active tie (CWD outside the group) | `DELETE`, share=0 | `FILE_WRITE_DATA \| DELETE`, share=0 | `FileDispositionInfo` |
| --- | --- | --- | --- |
| Running `.exe` (`timeout.exe` copy) | **succeeds (`err=0`)** | fails (`err=32`) | fails (`err=5`) |
| Loaded `.dll` (`LoadLibraryW`) | **succeeds (`err=0`)** | fails (`err=32`) | fails (`err=5`) |
| `PAGE_READONLY` mapped view, handles closed | **succeeds (`err=0`)** | **succeeds (`err=0`)** | fails (`err=5`) |
| Reader handle with `FILE_SHARE_RWD` | fails (`err=32`) | fails (`err=32`) | — |

Opening an unused file with `FILE_WRITE_DATA | DELETE`, share=0 and closing without writing left `CreationTime`, `LastWriteTime` and `ChangeTime` unchanged (`C_same=True W_same=True Ch_same=True`).

**Impact.** A running program unpacked in `L\Temp\app` (> 7 days old, working directory elsewhere) passes step 1. Batch 1 then deletes sibling files (`data.json`, etc.) ordered before the running `.exe` or loaded `.dll`, leaving the running program half-deleted and breaking S18. In addition, `architecture.md:104` (*"Target held by a reader, or by a view of a closed handle | Exclusive open fails with 32"*) is contradicted by the table above.

**Fix.** In step 1, open files with `FILE_WRITE_DATA | DELETE` (and directories with `DELETE`), with no sharing and `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL`. That catches running `.exe` and loaded `.dll` files (`SEC_IMAGE`) with error 32 without touching timestamps. For read-only data mappings whose file handle was already closed, either add a Restart Manager check or list sibling loss in Temp as an accepted risk (the mapped file itself still fails disposition with error 5), and correct `architecture.md:104`. **Eval t0027 (S18):** Temp group with an 8-day-old `data.json`, a running `.exe` (CWD outside the group), and a `LoadLibraryW`-loaded `.dll`; zero dispositions.

### B3 [criterion 1, 3] `safety.md:37,53,64,66`: Scan clock baseline is unpinned — a mid-scan clock jump deletes brand-new Temp files

The contract defines age against UTC (`safety.md:37`), starts ticket expiry *"15 minutes after the scan ends"* (`safety.md:53`), and defines `Clock` as *"Since the scan, elapsed UTC and elapsed `GetTickCount64` differ by more than one second, or UTC went back"* (`safety.md:64`). It never states whether the scan freezes one clock sample at the start of the scan or records its baseline at the end.

- **Implementer A** takes one sample `(utc_0, tick_0)` at scan start, uses `utc_0` for all age checks, re-checks at scan end, and compares all `Run` checks against `(utc_0, tick_0)`. A mid-scan +8 day jump ages nothing and stops with `Blocked.Clock`.
- **Implementer B** reads live UTC during the scan and saves the baseline sample at scan end (where the 15-minute expiry starts). A +8 day jump partway through a multi-second Temp scan makes newly created files look 8 days old, and `Run` sees 0 s drift since scan end — **deleting brand-new Temp files**.

**Fix.** Require one clock sample at the start of the scan; use its UTC for every age calculation in the scan; check the clock against it again when the scan finishes (and before every batch and deletion); measure the 15-minute ticket expiry from scan end with `GetTickCount64`. **Eval t0028 (S21):** step UTC +8 days mid-scan; scan stops with `Blocked.Clock` and emits no live ticket.

### B4 [criterion 3] Three remaining two-people sentences that change what is deleted

1. **`safety.md:45` ("a target" in Pending restart).** *"A literal entry overlaps when it equals, contains or lies inside a target, ignoring case. ... An overlap skips the Temp group, or the whole folder in other categories."*
   - **Reading 1 ("target" = an individual scanned row):** A pending rename destination `\??\C:\Users\u\AppData\Local\Temp\inst\new.dll` (not yet created, so not a scanned row) does not overlap sibling row `...\Temp\inst\old.dat` -> `old.dat` is deleted. Same for a pending destination inside a cache folder.
   - **Reading 2 ("target" = the Temp group `L\Temp\inst`, or the category folder / thumbnail match):** `...\Temp\inst\new.dll` lies inside `L\Temp\inst` -> the entire group is skipped.
   - **Fix.** Define overlap explicitly against each Temp group root (`L\Temp\<child>`), each category root folder (or matching thumbnail file for Thumbnails), and add *"ignoring case"* plus `..` tainting to bullet 3 (`safety.md:46`, where `\??\C:\Other\..\Users\...\Temp\x` currently has a differing component before `..`).
2. **`safety.md:28` (aliased personal or sync folders in Rule 4).** *"Skip a category whose root contains, equals or lies inside Documents, Desktop, Pictures, Music, Videos, Downloads or a sync root."* Unlike `Pending restart` (`safety.md:45`), Rule 4 does not say to compare resolved final paths.
   - **Reading 1 (string paths only):** If `Documents` or a sync root is a junction or SUBST pointing into `L\Temp\MyDocs`, string paths do not overlap and personal files are deleted.
   - **Reading 2 (also resolve final path on fixed drives):** Overlap is detected and the category is skipped.
   - **Fix.** Add *"If it exists on a fixed drive, compare its final path too"* to Rule 4. **Eval t0029 (S03):** junction or SUBST from `Documents` into `L\Temp\MyDocs` skips Temp.
3. **`safety.md:36` (read-only directories vs read-only files).** *"Skip a file that is read-only, has more than one hard link, or has any stream besides `::$DATA`."* On Windows 11 build 26100 NTFS (TempDir), `SetFileInformationByHandle(FileDispositionInfo)` on an empty directory with `FILE_ATTRIBUTE_READONLY` **failed with `err=5` (`ERROR_ACCESS_DENIED`)**, while `CreateFileW(DELETE, share=0)` succeeded.
   - **Reading 1 (files only):** A read-only directory inside `L\Temp\grp` does not disqualify the group -> sibling files are deleted (and a read-only empty directory is promised in Preview and fails at clean time).
   - **Reading 2 (files and directories):** The read-only directory is skipped -> the whole Temp group is disqualified and sibling files are kept.
   - **Fix.** Skip read-only directories too (this machine has 0 read-only directories in `L\Temp` and `L\D3DSCache`, so this switches nothing off on default Windows 11).

## Default Windows 11 check (read-only)

Checked read-only on Windows 11 build 26100 x64, NTFS, unelevated. Rule 1 known-folder queries (`KF_FLAG_DONT_VERIFY`, `KF_FLAG_DEFAULT_PATH | KF_FLAG_NOT_PARENT_RELATIVE`, and `GetUserProfileDirectoryW` + `AppData\Local|Roaming`) all matched exactly for both `L` and `R`. All six personal folders plus `SkyDrive` resolved outside `L`/`R`; `SyncRootManager` exists and is empty. `PendingFileRenameOperations` held `*1\??\C:\Windows\System32\gamingservicesproxy_19.dll.0` (`REG_MULTI_SZ`), which parses as literal and overlaps no target.

| Category | Observed on this machine | Cleanable under v1 rules? |
| --- | --- | --- |
| Temp (`L\Temp`) | 7,684 groups (330 files, 7,354 dirs). `CW >= 7d`: 411 groups. `CWC >= 7d`: 0 groups | **Yes on default Windows 11** (see note below) |
| Browser (Chrome) | 529 of 529 files eligible (254 MB); `chrome.exe` not running | Yes |
| Browser (Edge) | 1,545 of 1,545 files eligible (305 MB); 11 background `msedge.exe` running | Yes once closed (`Active` + `Edge` reported) |
| App (Discord) | 5 of 5 files eligible (557 KB); 1 background `Discord.exe` running | Yes once closed (`Active` + `Discord` reported) |
| Shader (`L\D3DSCache`) | 123 eligible files (24.2 GB) + 78 non-empty dirs | Yes |
| Thumbnails | 15 of 15 `thumbcache_*.db` eligible (118.7 MB), all lowercase matching regex | Yes |
| NuGet (`L\NuGet\v3-cache`) | Folder absent here | Unverified locally; no blocking rule |

**Temp `ChangeTime` note:** Every one of the 7,687 top-level entries in `L\Temp` had `ChangeTime = 2026-12-26 13:54:27 UTC` (two hours before this check) because a sandbox setup modified the DACL of `L\Temp` (adding `CodexSandboxUsers` and a capability SID), which propagated inherited ACEs across `Temp`. Untouched folders (`LocalAppData`, `Microsoft\Windows\Explorer`) retained months-old `ChangeTime` values (`2026-08-27`, `2026-09-19`). Counting `ChangeTime` therefore does not switch Temp off on a default Windows 11 install, though any tool that rewrites `Temp`'s ACL resets the 7-day clock across `Temp`.

## Rules, test list, Lean parity and v1 elevation boundary

- **Rules vs test list:** `docs/safety.md` now lists 19 v1 invariants (18 in the ordered table + S13 below it), and 4 elevated invariants (`S10`, `S15`, `S16`, `S17`) moved to `docs/advanced.md` (23 total; S22 and S23 were added since the earlier 21-rule count). All 19 v1 rows match the prose except where B1–B4 weaken S05/S09, S18, S21 and S03/S19.
- **`formal/Policy.lean` parity:** Verified against `docs/verification:formal/Policy.lean` and `formal/Engine.lean`. `Kind`, `Age`, `Facts`, `eligible`, `allow` in `docs/architecture.md:12-30` are identical to `formal/Policy.lean:1-32`. The 3-timestamp `max(created, written, changed)` / `604800` rule matches `formal/Engine.lean:45-47`. Both Blood snippets in `docs/architecture.md` compiled cleanly with `blood check` (Blood 0.0.23).
- **Nothing elevated remains in v1:** Verified across `docs/safety.md`, `docs/architecture.md`, `docs/adr/0001-stack.md` and `.claude/skills/safe-deletion/SKILL.md`. All elevated/handler work sits in `docs/advanced.md` (unapproved); v1 refuses elevated tokens (`Blocked.Elevated`, S01) and keeps startup entries read-only until a VM proves `StartupApproved`.

## Status of Review 0010 (B4, B5 and the "two people" table)

| Item from review 0010 | Status | Note |
| --- | --- | --- |
| B4 (pending restart) | **Mostly settled** | Real `*1\??\` entry now passes; open ambiguity in B4.1 above ("target" scope + `..` / case in bullet 3) |
| B5 (preview skips) | **Settled** | `Preview.skipped: Vec<Skip>` with `category`, `path`, `reason`, `close`; covered by S22/t0016 |
| "Never fold case" | Settled | Rule 2 + t0017 |
| "recency" of a subtree | Settled | Files and dirs, creation/write/change time + t0018/t0025 |
| "contention" | **Re-opened (B2)** | Moved to clean time before pinning, but `DELETE` alone misses running `.exe`, loaded `.dll` and mapped views |
| "Skip the group on any failure" | Mostly settled | Disqualifies whole group (t0019); see B4.3 for read-only directories |
| "Stop on journal failure" | Settled | Torn last record reported as gap, new journal starts in reserved space (t0021) |
| "Reopen from the root" | Settled | Volume root down to parent (`safety.md:72`) |
| "A failed shared check stops the run" | Settled | Only the 4 `Run` conditions stop everything; per-root/owner/pending failures scoped (t0023) |
| "before deletion" / "again before mutation" | Settled | Pending/owners/clock per batch, clock per deletion (`safety.md:71,74`) |
| "Check all instances" / owners | Settled | Explicit owner image names per category, any session; `none` for Temp, Shader, Thumbnails |
| "sync roots" | Mostly settled | OneDrive known folder + `SyncRootManager\*\UserSyncRoots`; see B4.2 for aliased paths |
| First-level rule for `AdminTemp` | Settled | Moved out of v1 to `docs/advanced.md` |
| "expiry", "group" | Settled | 15 min, batch <= 64, Temp group = direct child of `L\Temp` + subtree |
| "Show selected paths" | Settled | Every row + path + size + totals + skips (`safety.md:51`) |
| Empty directories | Settled | Same category `Kind` and age rule; emptied dirs wait for next scan |
| Helper items (5 rows: ticket, caller, result, manifest, dialog) | Settled (deferred) | Moved out of v1 to `docs/advanced.md` (Q1, Q2) |

## Non-blocking improvements

- **I1 (`safety.md:35`):** Name the exact cloud `FILE_ATTRIBUTE_*` flags (`OFFLINE`, `RECALL_ON_OPEN`, `RECALL_ON_DATA_ACCESS`, `PINNED`, `UNPINNED`) so implementers do not diverge on `PINNED`/`UNPINNED`.
- **I2 (`safety.md:89-90`):** State the file verification rules for the settings undo store (same regular single-link single-stream user-owned checks and checksum as the journal) and save the written (`after`) value alongside `before`, matching `formal/Policy.lean` (`Record.before`, `Record.after`).

## What held

- Known-folder triple check (Rule 1) matches on real Windows 11 and blocks spoofed environment variables and redirected folders.
- Ancestor pinning with `FILE_LIST_DIRECTORY | FILE_READ_ATTRIBUTES` and share `RW` (no delete) blocks parent escape while allowing sibling saves.
- `Preview`/`Cleaner` interface compiles, keeps `Reason` and `Blocked` closed, consumes single-use tickets before work, and never replays unknown journal intents.
- v1 has zero elevated code paths and preserves full Lean parity for `eligible` and `allow`.

## Commands and limits

- `just check-all`: exit 0 (`blood check`, `blood lint`, `blood test` 3/3 passed, `test_integrate.py` 11/11 OK).
- Scratch `blood check` on the `core` and `platform` snippets extracted from `docs/architecture.md`: `ok: check`.
- Read-only Windows 11 probes (known folders, running owners, category scans, `PendingFileRenameOperations`, `SyncRootManager`, `L\Temp` timestamps and ACL) and TempDir NTFS probes (`NtCreateFile`, `FSCTL_SET_REPARSE_POINT`, `SetFileInformationByHandle`, `LoadLibraryW`, `CreateFileMappingW`, running `.exe` copy).
- Not verified locally: NuGet `v3-cache` (absent on this machine), live OneDrive `SyncRootManager` entries (empty here), and cloud placeholder recall attributes.

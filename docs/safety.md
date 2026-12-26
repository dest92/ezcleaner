# Windows safety contract, v1

v1 deletes regenerable files of the signed-in user, without elevation, and changes a few reversible settings. It protects against mistakes, bugs, odd file systems, programs working at the same time and crashes. A hostile program with the same rights is out of scope: it can already delete these files. Everything elevated or run by Windows is in [advanced.md](advanced.md) and is not approved.

**Default answer: skip.** An unknown input or a failed check skips the entry. Only the four conditions in [Run](#run) stop everything.

## What may be deleted

`L` and `R` are the user's LocalAppData and RoamingAppData. Nothing else is ever a target.

| Category | Exact scope | Minimum age | Owners |
| --- | --- | --- | --- |
| Temp | Everything below `L\Temp` | 7 days | none |
| Browser | `L\Google\Chrome\User Data\Default\Cache\Cache_Data` | 0 | `chrome.exe` |
| Browser | `L\Microsoft\Edge\User Data\Default\Cache\Cache_Data` | 0 | `msedge.exe` |
| App | `R\Discord\GPUCache` | 0 | `Discord.exe` |
| Shader | `L\D3DSCache` | 0 | none |
| Thumbnails | Direct children of `L\Microsoft\Windows\Explorer` matching `^thumbcache_[a-z0-9_]+\.db$` | 0 | none |
| NuGet, off by default | `L\NuGet\v3-cache` | 0 | `nuget.exe`, `dotnet.exe`, `MSBuild.exe`, `devenv.exe` |

Deletion is permanent, and the confirmation says so. Caches may need downloads or recompilation. A root itself is never removed.

## Roots and names

1. Ask Windows for the [known folder](https://learn.microsoft.com/en-us/windows/win32/api/shlobj_core/nf-shlobj_core-shgetknownfolderpath) with `KF_FLAG_DONT_VERIFY`, again with `KF_FLAG_DEFAULT_PATH | KF_FLAG_NOT_PARENT_RELATIVE`, and for the token's profile folder plus `AppData\Local` or `AppData\Roaming`. All three must be equal, ignoring case. Never read environment variables or open a network path.
2. The root must be on a fixed NTFS volume. Open each component without following links, find its file ID in the parent's listing, and require that name to equal the expected one ignoring case. From then on use only the listed name, compared exactly.
3. A root that fails skips only the categories that use it.
4. Skip a category whose root contains, equals or lies inside Documents, Desktop, Pictures, Music, Videos, Downloads or a sync root. Sync roots are the OneDrive known folder and the user's paths under `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\SyncRootManager\*\UserSyncRoots`. If one of these places cannot be determined, skip every category. An absent OneDrive or `SyncRootManager` is not a failure.
5. Below a root, skip a name that is empty, reserved, not valid UTF-16, contains a separator, colon or control character, or ends in a dot or space. Skip both names when two in one folder differ only in case. Never trim or repair a name.

## Scan

The scan opens files for attributes and directories for listing, and shares everything, so it disturbs no program. It never reads content.

- **Skip and never enter** a reparse point of any kind, or an offline, recall or other cloud entry.
- **Skip** a file that is read-only, has more than one hard link, or has any stream besides `::$DATA`. On a directory, `FileStreamInfo` error 38 means no stream; every other error skips.
- **Age** is whole seconds since the newest of creation and write time. A missing or future time skips. Temp needs at least 604,800 seconds.
- **An empty directory** below a root is a row of its category, with the same age rule. A directory emptied by a clean waits for a later scan.
- **Temp works in groups.** A group is one direct child of `L\Temp` with everything below it. Any file or directory in it that is skipped, or was created or written within 7 days, disqualifies the whole group.
- **Owners.** While a process with an owner's image name runs, in any session, its folder is skipped and the program to close is named. Edge and Discord often stay in the background without a window. An unreadable process list skips every folder that has owners.

**Pending restart.** Read `PendingFileRenameOperations` and, when present, `PendingFileRenameOperations2` under `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager`, by byte length, because an empty string inside is normal. An absent value is empty. Check every non-empty string on its own:

- It is literal when it is `\??\`, optionally preceded by `*` and digits, by `!`, or by both in that order, then a drive path whose components pass rule 5 and contain no `~`.
- A literal entry overlaps when it equals, contains or lies inside a target, ignoring case. If it still exists on a fixed drive, its final path is compared too. An overlap skips the Temp group, or the whole folder in other categories.
- Any other entry skips Temp, unless its drive or a component before the doubtful part already differs from the path of `L\Temp`.
- A value that cannot be read, or is not `REG_MULTI_SZ`, skips Temp.

## Preview and consent

The preview lists every row with its path and size, and totals per category. It also lists everything skipped: category, path when there is one, reason, and the program to close. Skips may be shown grouped by reason. Nothing is omitted silently.

A random 128-bit ticket binds the rows, the selection and the user. It lives in memory, expires 15 minutes after the scan ends, and is void after an edit, cancel, new scan or exit. `clean` consumes it before any work. Cleaning never adds a row.

## Run

These four conditions stop everything, and the app says which one it is:

| Condition | Rule |
| --- | --- |
| Elevated | The app's token is elevated, as with UAC disabled or the built-in Administrator. v1 does not run this way |
| Running | Another instance of this user holds the journal. The second one says so and reads nothing from it |
| Journal | It cannot be reserved, verified, written or flushed |
| Clock | Since the scan, elapsed UTC and elapsed `GetTickCount64` differ by more than one second, or UTC went back |

A clock sample reads ticks, UTC and ticks again. If the two tick reads are more than 100 ms apart it is repeated, and the third failure stops the run.

Work through each Temp group, or each folder of another category, in **batches** of at most 64 rows:

1. Before the first batch of a Temp group, repeat all scan checks on the whole group. Then test contention: open every file and directory in it for `DELETE` with no sharing, and close it. Test before pinning, because our own pin would fail the test. Any failure skips the group.
2. Before every batch, check the pending lists, owners and clock again. Write the batch's intents to the journal and flush.
3. For each row, open every directory from the volume root down to the parent, each relative to the one before, with [`NtCreateFile`](https://learn.microsoft.com/en-us/windows/win32/api/winternl/nf-winternl-ntcreatefile): `FILE_LIST_DIRECTORY | FILE_READ_ATTRIBUTES`, sharing read and write but **not** delete, and `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL`. Only then compare each one's name, volume and 128-bit ID with the scan. Hold them all until the row is closed. Attributes alone would let a parent [move away](architecture.md#native-evidence).
4. Open the target relative to its parent with `FILE_READ_ATTRIBUTES | DELETE`, plus `FILE_LIST_DIRECTORY` for a directory, and no sharing. Its ID, size, creation, write and change times, attributes, link count and streams must equal the scan. A directory must be empty.
5. Check the clock, set `FileDispositionInfo` on that same handle and close it. Never delete by path, recursively, or by changing attributes or permissions. Never retry.
6. Flush the batch's results before the next batch.

If a row of a Temp group is skipped, skip the rest of that group. Report each row as requested, skipped with a reason, unknown or unattempted. Never claim freed space from a request.

## Journal

`L\ezcleaner\journal` is a 1 MiB ring of fixed-size records, neither sparse nor compressed. It is filled and flushed when the app first starts, so a full disk can still be cleaned. It is held open without sharing while the app runs. Before use, require a regular single-link file with one stream, reached without links and owned by the user.

Each record has a version, sequence, run, row, file ID, action, result and checksum, and no path. A batch never overwrites records of an unfinished one. After a crash, an intent without a result is **unknown** and is never replayed. A torn last record is reported as a gap, and a new journal starts in the same reserved space. Cleaning again always needs a new scan and confirmation.

## Settings and startup entries

v1 changes four settings of the current user (file extensions, hidden items, dark mode, mouse acceleration) and enables or disables the user's own startup entries. Machine-wide entries are shown, not changed.

- Before writing, save and flush the user's SID, the setting, and its previous existence, type and exact bytes. If that fails, write nothing. These records are kept apart from the ring until undone.
- Undo only while the live value still equals what we wrote. Restore the exact bytes and type, or the original absence, and verify. Otherwise change nothing and report the conflict.
- A change of several values that fails midway rolls back in reverse order. If that fails too, report it and never retry alone.
- Skip a setting that a policy controls, or when that is unknown. Never restart Explorer. Never delete a startup command or shortcut: change only its `StartupApproved` value, after a VM proves that undocumented format.

## Accepted risks

- **A stream or metadata change** made between the last check and the deletion is lost. File sharing does not exclude it.
- **A clock already ahead at the scan** makes recent files look old. **A clock that was behind when a file was written**, as after a dead firmware battery, does the same. Local clocks cannot reveal either.
- **An old file moved directly into `L\Temp`** keeps its old creation and write times, so it can qualify at once. Inside a folder, the folder's new write time protects it.
- **An owner that starts during a batch** may lose up to 64 cache files it has not opened yet.

## Tests before the engine may delete outside a TempDir

All rows must pass, in this order, as executable [regressions](rdd.md). Use fakes for tokens, folders, registry, processes and clocks, and a new NTFS TempDir for both sides of every native operation. IDs are never reused; S10 and S15 to S17 are in [advanced.md](advanced.md).

| # | ID | Must hold | Test |
| --- | --- | --- | --- |
| 1 | S07 | Temp needs a week | Every kind and age. 604,799, 604,800 and 604,801 seconds, missing and future times |
| 2 | S08 | `allow` needs checked, unchanged and confirmed | All combinations |
| 3 | S01 | v1 work is unelevated and never Advanced | Both flags for every kind. An elevated token stops with its reason |
| 4 | S02 | Targets are strictly below a verified root | Spoofed environment, redirected folder, SUBST, network, non-NTFS, root listed in another case. One bad root leaves the others working |
| 5 | S03 | No target touches a personal or sync folder | Overlap in both directions, a registered sync root, an unreadable list |
| 6 | S04 | Only listed names authorize | Short names, case twins, `..`, `NUL.txt`, trailing dot, `x:y`, `\\?\`, UNC |
| 7 | S05 | No link is followed, nothing is downloaded | Symlink, junction, mount, unknown tag, offline and recall flags at each depth |
| 8 | S06 | Only plain single-link files and empty directories | Hard link, extra stream, truncated stream data, late child, error 38 on a file and on a directory |
| 9 | S18 | One recent, busy or skipped entry protects its Temp group | Locked file, new file, new directory, link, extra stream, and a process with only its working directory there. The scan makes no exclusive open |
| 10 | S19 | No target overlaps a pending restart | `\??\`, `!\??\`, `*1\??\`, empty and stale strings, short name, other drive, unreadable value, second value |
| 11 | S20 | A running owner protects its cache | Owner without a window, owner started after the preview, unreadable list |
| 12 | S22 | Every omission is shown with its reason | An active owner names its program; a skipped folder gives its path |
| 13 | S14 | Only the live ticket for the shown rows works | Edit, rescan, cancel, expiry, double click, restart, another selection |
| 14 | S21 | A clock step after the scan stops the run | Eight-day jump before the scan (accepted) and after it (stops) |
| 15 | S09 | Only the confirmed object is deleted | Replaced file; changed size, times or ID; junction swap. A parent cannot be moved out while a sibling save works |
| 16 | S11 | A busy or refused file is left alone | Reader, mapped view, read-only, denied. Neighbors intact, no second attempt |
| 17 | S23 | A full disk or a second instance is harmless | No free space after reservation, no space to reserve, second instance during a batch |
| 18 | S12 | Every deletion has a flushed intent and none is replayed | Fail each write and flush, stop the process at each step, tear the last record |

S13 covers settings, not the engine: undo is an exact round trip or a refusal. Test absent, empty and typed values, conflicts, damaged records, another SID and a failure at each write before any setting may change.

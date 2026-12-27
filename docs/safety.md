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
2. The root must be on a fixed NTFS volume. Open each component without following links, find its file ID in the parent's listing, and require that name to equal the expected one ignoring case. From then on use only the listed name, compared exactly. A component that opens but is not listed, such as an 8.3 name, fails the root.
3. A root that fails skips only the categories that use it.
4. Skip a category whose root contains, equals or lies inside Documents, Desktop, Pictures, Music, Videos, Downloads or a sync root, ignoring case. If such a place exists on a fixed drive, compare its final path too; if it does not exist, compare that of the nearest folder above it that does. Sync roots are the OneDrive known folder and this user's paths, never another's, under `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\SyncRootManager\*\UserSyncRoots`, where each value is named by a SID; a name that is no SID, or a list that cannot be read, is a place that cannot be determined. If one of these places cannot be determined, or no folder above it exists, as on an absent or network drive, skip every category. An absent OneDrive or `SyncRootManager` is not a failure.
5. Below a root, skip a name that is empty, reserved, not valid UTF-16, contains a separator, colon or control character, or ends in a dot or space. Skip both names when two in one folder differ only in case. Never trim or repair a name.

## Scan

The scan opens files for attributes and directories for listing, and shares everything, so it disturbs no program. It never reads content.

- **Skip and never enter** a reparse point of any kind, or an entry with the attribute `OFFLINE`, `RECALL_ON_OPEN`, `RECALL_ON_DATA_ACCESS`, `PINNED` or `UNPINNED`.
- **Skip** a read-only file or directory, a file with more than one hard link, and anything with a stream besides `::$DATA`. On a directory, `FileStreamInfo` error 38 means no stream; every other error skips.
- **Clock.** One sample taken when the scan starts gives the UTC for every age, also when a check is repeated in Run. The clock is checked against that sample when the scan ends; a failure gives no ticket. A sample reads ticks, UTC and ticks again. If the two tick reads are more than 100 ms apart it is repeated, and the third failure stops.
- **Age** is whole seconds since the newest of creation, write and change time, for files and directories in every category. A missing or future time skips. Temp needs at least 604,800 seconds.
- **An empty directory** below a root is a row of its category, with the same age rule. A directory emptied by a clean waits for a later scan.
- **Temp works in groups.** A group is one direct child of `L\Temp` with everything below it. Any file or directory in it that is skipped, or was created, written or changed within 7 days, disqualifies the whole group.
- **Owners.** While a process with an owner's image name runs, in any session, its folder is skipped and the program to close is named. Edge and Discord often stay in the background without a window. An unreadable process list skips every folder that has owners.

**Pending restart.** Read `PendingFileRenameOperations` and, when present, `PendingFileRenameOperations2` under `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager`, by byte length, because an empty string inside is normal. An absent value is empty. Check every non-empty string on its own:

- It is literal when it is `\??\`, optionally preceded by `*` and digits, by `!`, or by both in that order, then a drive path whose components pass rule 5 and contain no `~`.
- A literal entry overlaps a Temp group, another category's folder or a matching thumbnail file when it equals, contains or lies inside it, ignoring case, whether or not the entry exists. If it exists on a fixed drive, its final path is compared too. An overlap skips that group, folder or thumbnail.
- Any other entry skips every category if it has a `.` or `..` component. Otherwise it skips each category folder unless its drive or a component before the doubtful part differs from the path of that folder, ignoring case.
- A value that cannot be read, or is not `REG_MULTI_SZ`, skips every category.

## Preview and consent

The preview lists every row with its path and size, and totals per category. It also lists everything skipped: category, path when there is one, reason, and the program to close. When a personal or sync folder that could not be determined leaves every category, its path is given, here and in the result of a clean. Two causes have no path and are told as such: the list of sync roots could not be read, and Windows did not give a personal folder, or gave no readable path for it. An AppData folder that Windows does not give, or whose three answers do not agree, leaves only the categories that use it, as not checked and without a path. Skips may be shown grouped by reason. Nothing is omitted silently.

A random 128-bit ticket binds the rows, the selection and the user. It lives in memory, expires 15 minutes after the scan ends by `GetTickCount64`, and is void after an edit, cancel, new scan or exit. `clean` consumes it before any work. Cleaning never adds a row. A category asked for twice is scanned once, so an object has one row and at most one attempt per run. A cancel during a scan leaves no ticket.

## Run

These four conditions stop everything, and the app says which one it is:

| Condition | Rule |
| --- | --- |
| Elevated | The app's token is elevated, as with UAC disabled or the built-in Administrator. v1 does not run this way |
| Running | Another instance of this user holds the journal. The second one says so and reads nothing from it. Also the answer to a scan, clean or reset asked for while another is in progress, which goes on unchanged |
| Journal | It cannot be reserved, verified, written or flushed |
| Clock | Since the sample at the start of the scan, elapsed UTC and elapsed `GetTickCount64` differ by more than one second, or either went back |

**Every open below** uses [`NtCreateFile`](https://learn.microsoft.com/en-us/windows/win32/api/winternl/nf-winternl-ntcreatefile) relative to the parent's handle, starting at the volume root, with `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL`, plus `FILE_NON_DIRECTORY_FILE` for a file. Windows rejects `FILE_DIRECTORY_FILE` together with `FILE_OPEN_NO_RECALL`, so check on the handle that a directory is one.

Work through each Temp group, or each folder of another category, in **batches** of at most 64 rows:

1. Before the first batch of a Temp group, repeat all scan checks on the whole group. Then test contention with no sharing: open each file for `FILE_WRITE_DATA | DELETE`, which also fails for a running program or loaded DLL, and each directory for `DELETE`. Close it without writing. Pin the parents as in step 3, go children first, and release our own pin on a directory before testing it. Any failure skips the group.
2. Before every batch, check the pending lists, owners and clock again. Write the batch's intents to the journal and flush.
3. For each row, open every directory from the volume root down to the parent, with `FILE_LIST_DIRECTORY | FILE_READ_ATTRIBUTES`, sharing read and write but **not** delete. Only then compare each one's name, volume and 128-bit ID with the scan, and require a directory that is not a reparse point and has no cloud attribute. Hold them all until the row is closed. Attributes alone would let a parent [move away](architecture.md#native-evidence).
4. Open the target with `FILE_READ_ATTRIBUTES | DELETE`, plus `FILE_LIST_DIRECTORY` for a directory, and no sharing. Its ID, size, creation, write and change times, attributes, link count and streams must equal the scan. A directory must be empty.
5. Check the clock, set `FileDispositionInfo` on that same handle and close it. Never delete by path, recursively, or by changing attributes or permissions. Never retry.
6. With the parents still held, look once for the same name below the parent, for attributes only and without following a link. Not there, or another ID: the row is **removed**. The same ID, or no answer, as while another program holds the object: it stays **requested**. A new object under that name is never touched.
7. Flush the batch's results before the next batch.

If a row of a Temp group is skipped, skip the rest of that group. Report each row as removed, requested, skipped with a reason, unknown or unattempted. The app may say "deleted" (`borrado`) or claim freed space only for removed rows.

## Journal

`L\ezcleaner\journal` is 8 KiB, neither sparse nor compressed. It is filled and flushed when the app first starts, so a full disk can still be cleaned. It is held open without sharing while the app runs. `L`, `ezcleaner` and the file are opened in that order, each of the last two relative to the handle before it, and created there when missing. Both directories are held without delete sharing until the file is verified, and must be ordinary ones reached without links. So nothing is created on the far side of a link, even one put there meanwhile. Before use, require a regular single-link file with one stream, reached without links and owned by the user. It has two pages, written in turn and flushed each time. A page holds one whole batch: version, number, run, whether it is an intent or settled, up to 64 rows with their file IDs and results, and a checksum over every byte. The rest is filled from a hash of the content, so parts of two pages never make a sound one. It has no path. Each write replaces the older page, so the last truth stays in the other one until the new page is on disk. The two numbers must follow each other; they go round and have no end.

The page with the newest number tells what happened: an intent without results means that its rows are **unknown**, and they are never replayed. If the other page is damaged, by a cut write or in any other way, that is reported as a gap. Every byte belongs to a page, so any damaged byte is noticed. Only an empty or missing file is a first use and starts silently. A file that is short or has no sound page is damaged. If it holds only zeros and parts of the first two, empty pages, a cut first write may have left it, but so may damage. It is then set up again without asking, by the writes of the reset below, and told as a gap. Any other damaged file is refused until the user resets it. Unknown rows and gaps are reported until the user's next confirmed clean, whose first write replaces the older or damaged page. Cleaning again always needs a new scan and confirmation.

The app may offer to reset a damaged journal, with an explicit confirmation of its own. The reset passes the same file checks and works on the same open file. It writes and flushes one page that says so, newer than whatever the other page holds, and only then brings a short file to full size. A cut therefore leaves the journal damaged, reset or with a gap, never an old clean result. A file that cannot be read is not reset. The reset never deletes or replaces the file by path, touches nothing else, and reports that the previous result is unknown. It never leads into a clean: a new scan and confirmation follow.

## Settings and startup entries

v1 changes four settings of the current user (file extensions, hidden items, dark mode, mouse acceleration). It may list startup entries read-only. Changing them is blocked until a VM proves the undocumented `StartupApproved` format and this contract is updated.

- Before writing, save and flush the user's SID, the setting, and the existence, type and exact bytes both before and after, with a checksum. If that fails, write nothing. These records live in their own file until undone, and it must pass the same checks as the journal before every use. The first change creates it, never a look at the settings.
- Undo only while the live value still equals what we wrote. Restore the exact bytes and type, or the original absence, and verify. Otherwise change nothing and report the conflict. Only an explicit answer from the user, valid for exactly the values shown, may then restore the earlier state or keep the current one.
- A change of several values that fails midway rolls back in reverse order. If that fails too, report it and never retry alone.
- Skip a setting that a policy controls, or when that is unknown. Never restart Explorer.

## Accepted risks

- **A stream or metadata change** made between the last check and the deletion is lost. File sharing does not exclude it.
- **A clock already ahead at the scan** makes recent files look old. **A clock that was behind when a file was written**, as after a dead firmware battery, does the same. Local clocks cannot reveal either.
- **A program that mapped a Temp file read-only and closed it** is not detected. Windows refuses to delete that file, but others in its group may already be gone.
- **An owner that starts during a batch** may lose up to 64 cache files it has not opened yet.

## Tests before the engine may delete outside a TempDir

All rows must pass, in this order, as executable [regressions](rdd.md). Use fakes for tokens, folders, registry, processes and clocks, and a new NTFS TempDir for both sides of every native operation. IDs are never reused; S10 and S15 to S17 are in [advanced.md](advanced.md).

| # | ID | Must hold | Test |
| --- | --- | --- | --- |
| 1 | S07 | Temp needs a week | Every kind and age. 604,799, 604,800 and 604,801 seconds, missing and future times, each of the three times newest in turn. An old file moved into Temp today is skipped |
| 2 | S08 | `allow` needs checked, unchanged and confirmed | All combinations |
| 3 | S01 | v1 work is unelevated and never Advanced | Both flags for every kind. An elevated token stops with its reason |
| 4 | S02 | Targets are strictly below a verified root | Spoofed environment, redirected folder, SUBST, network, non-NTFS, root listed in another case. One bad root leaves the others working |
| 5 | S03 | No target touches a personal or sync folder | Overlap in both directions, a registered sync root, an unreadable list, Documents as a junction or SUBST into `L\Temp` (t0029) |
| 6 | S04 | Only listed names authorize | Short names, case twins, `..`, `NUL.txt`, trailing dot, `x:y`, `\\?\`, UNC |
| 7 | S05 | No link is followed, nothing is downloaded | Symlink, junction, mount, unknown tag, each cloud attribute, at each depth, also when swapped in after the scan |
| 8 | S06 | Only plain single-link files and empty directories | Hard link, extra stream, truncated stream data, late child, error 38 on a file and on a directory |
| 9 | S18 | One recent, busy or skipped entry protects its Temp group | Locked file, new file, new directory, link, extra stream, read-only directory, a process with only its working directory there, and a running program or loaded DLL (t0027). The scan makes no exclusive open |
| 10 | S19 | No target overlaps a pending restart | `\??\`, `!\??\`, `*1\??\`, empty and stale strings, short name, `..`, other case, other drive, unreadable value, second value, a new name inside a group |
| 11 | S20 | A running owner protects its cache | Owner without a window, owner started after the preview, unreadable list |
| 12 | S22 | Every omission is shown with its reason | An active owner names its program; a skipped folder gives its path |
| 13 | S14 | Only the live ticket for the shown rows works | Edit, rescan, cancel, expiry, double click, restart, another selection |
| 14 | S21 | A clock step after the scan stops the run | Eight-day jump before the scan (accepted), during it (t0028) and after it (both stop) |
| 15 | S09 | Only the confirmed object is deleted | Replaced file; changed size, times or ID. An empty directory moved out, with its times restored and a junction in its place (t0026). A parent cannot be moved out while a sibling save works |
| 16 | S11 | A busy or refused file is left alone | Reader, mapped view, read-only, denied. Neighbors intact, no second attempt |
| 17 | S23 | A full disk or a second instance is harmless | No free space after reservation, no space to reserve, second instance during a batch |
| 18 | S12 | Every deletion has a flushed intent and none is replayed | Fail each write and flush, stop the process at each step, tear the last record |

S13 covers settings, not the engine: undo is an exact round trip or a refusal. Test absent, empty and typed values, conflicts, damaged records, another SID and a failure at each write before any setting may change.

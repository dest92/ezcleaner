# Windows safety contract

Protect against mistakes, bugs, odd filesystems, normal concurrent use and
crashes. An elevated run must also withstand a malicious unelevated caller.
Hostile peers with equal or higher rights are outside the threat model.
Unknown input or failed check means **skip**. A failed shared check stops the run.

## Main button

Use the interactive user's verified LocalAppData (`L`) or RoamingAppData (`R`).
These are exact scopes. File deletion is permanent after preview and confirmation.
Shell recycling would resolve names again. There is no deletion undo.

| Rule | Allowed scope | Minimum age |
| --- | --- | --- |
| User Temp | Ordinary files below `L\Temp`, including subdirectories | 7 days |
| Browser | `L\Google\Chrome\User Data\Default\Cache\Cache_Data` and `L\Microsoft\Edge\User Data\Default\Cache\Cache_Data` | 0 |
| App | `R\Discord\GPUCache` | 0 |
| Shader | `L\D3DSCache` | 0 |
| Thumbnails | Direct children of `L\Microsoft\Windows\Explorer` matching `^thumbcache_[a-z0-9_]+\.db$` only | 0 |
| Developer (off by default) | `L\NuGet\v3-cache` | 0 |

A week protects recent work in general Temp. Warn that old files there are
lost. Exact caches are regenerable but may require downloads or recompilation.
Skip busy files everywhere and active app caches. No profile-wide rules,
environment overrides or fuzzy matching.

## Advanced

Each item starts unchecked, outside Main, with its own warning and confirmation.
Only at execution request the [single-use elevated helper](architecture.md#advanced-boundary)
with category ID and ticket. Never broaden scope on failure.

**Windows-managed exception to same-item preview.** For handlers and the
Recycle Bin, preview one category on one volume with the explicit warning
“Windows decides the final contents. Files added after preview may be lost.”
Use only the named `VolumeCaches` key in process via `IEmptyVolumeCache` for
handlers. Never run `cleanmgr`, write `StateFlags*` or launch external cleanup
commands. Require [scope verification](architecture.md#handler-evidence) first.

| Item | Warning shown before confirmation | Mechanism |
| --- | --- | --- |
| Previous Windows (`Windows.old`) | You can no longer go back to the previous version and may lose files outside the personal folders we checked. | `Previous Installations` via [IEmptyVolumeCache](https://learn.microsoft.com/en-us/windows/win32/api/emptyvc/nn-emptyvc-iemptyvolumecache) after S17 |
| Windows Update leftovers | Installed updates may no longer be removable. | `Update Cleanup`, never `/ResetBase` |
| Delivery Optimization | Windows downloads the files again if needed. | `Delivery Optimization Files` |
| Prefetch | Apps may open slower until Windows rebuilds the cache. | Elevated engine, direct children of `Windows\Prefetch` matching `^[A-Z0-9][A-Z0-9_. -]*-[0-9A-F]{8}\.pf$` only |
| Recycle Bin | Those files cannot be recovered. | [Query](https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shqueryrecyclebinw) then [SHEmptyRecycleBinW](https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shemptyrecyclebinw) for one explicit drive and the same user, never walk `$Recycle.Bin` |
| Memory dumps | Every top-level `%WINDIR%\*.dmp` file is lost. | `System error memory dump files` |
| Minidumps | Matching `*.dmp` files and directories under `%WINDIR%\Minidump` are lost recursively, including directory contents. | `System error minidump files` |
| Windows Temp | Temporary diagnostics are lost. | Elevated engine, verified `Windows\Temp` only, 7 days |

Defer Windows Error Reporting until a VM verifies its recursive scope and
pre-cleanup command. Never offer `DownloadsFolder`, personal folders, registry cleaning, raw WinSxS,
Installer or update-store deletion, restore points or event logs.

**Previous Windows refusal.** Before offering the item and again immediately
before invocation, enumerate every profile under `Windows.old\Users` read-only.
Recursively inspect Documents, Pictures, Desktop, Videos, Music, Downloads and
OneDrive (including account variants). Apply the same no-follow and no-recall
walk. Any file, ambiguous entry, link, inaccessible or incomplete check blocks
the item. Report where files were found or which path could not be checked.
Only a complete listing proves absence. No override. The check cannot see
[files stored elsewhere](https://support.microsoft.com/en-us/windows/deployment/install-upgrade/retrieve-files-from-the-windows-old-folder-after-a-windows-upgrade).

## Required evidence

Each row needs a [regression](rdd.md). See [review 0003 inputs](../regressions/review-0003.md).
**P** is a pure implication
over [core facts](architecture.md#decision-core). **W** requires Windows or
host evidence. Platform must establish every input, including isolation.
Inject mappings, tokens, settings, handlers and faults. Use
barriers and owned NTFS TempDirs. Never test on system or personal data.

| ID | Invariant | Deterministic test |
| --- | --- | --- |
| S01 P | Authorization requires Main and unelevated for user work, or Advanced and elevated for system work. | Cross every kind with both routes and token states. |
| S02 W | Every engine target is strictly below its verified allowlisted root on fixed local NTFS. | Inject `TEMP=C:\`, spoofed AppData, SUBST, remote drive, missing folder and changed volume. |
| S03 W | No engine target overlaps a protected personal or sync tree in either direction. | Map Documents into Temp and Temp inside OneDrive, including aliases. |
| S04 W | Only exact enumerated long UTF-16 names can authorize a component. | Reject 8.3 aliases, case twins, sibling prefixes, `..`, `NUL.txt`, trailing dots/spaces, UNC, `\\?\`, `\\.\` and `x:y`. |
| S05 W | No walk follows a reparse point or hydrates a placeholder. | Inject symlink, junction, mount, unknown tag, offline and recall flags at every depth. Assert no descent or data read. |
| S06 W | Every engine disposition targets a regular single-link file with only its unnamed stream or a verified empty descendant directory. | Add a hard link, alternate data stream (ADS) or late child. Test directory versus file error 38 and truncated stream data (t0011). |
| S07 P | Temp requires `Week`, other engine files require `Week` or `Recent` and only managed actions accept `Unused`. | Exhaust kind × age. At the adapter test 604799/604800/604801 seconds, future times and clock rollback. |
| S08 P | Allow implies all of `checked`, `unchanged` and `confirmed`. | Clear each flag separately and exhaust their combinations. |
| S09 W | Each engine disposition uses the handle that matched a unique confirmed row under pinned ancestors. | Move a parent out of root while saving a sibling (t0003). Only the move must fail. Reject junction swaps, changed ID, size, times and additions. |
| S10 P/W | Elevated engine authorization requires verified exclusion of lower-rights writes through disposition (`isolated`). | Inject user owner with restrictive DACL, inherited write and late ADS or link changes (t0010). Require refusal. |
| S11 W | A busy, mapped, read-only or failed candidate is skipped without forcing access or retrying by path. | Mix a good file, denied disposition, locked reader and mapped writer. Check exact handles, outcomes and intact sentinels. |
| S12 W | Every mutation has a flushed intent and no incomplete operation is automatically replayed. | Fail each write/flush and crash mid-group. Expect unknown outcomes for unresolved intents and later groups unattempted. |
| S13 W | Undo restores the exact previous state only if the applied state still matches. | Fake absent, empty and typed values, conflicts, damaged records and crashes at each write. Require exact round trip or refusal. |
| S14 W | Only a live single-use ticket for the current displayed selection can set `confirmed`. | Select Temp alone, then edit, rescan, cancel, expire, double click or restart (t0012). No excluded row or stale ticket works. |
| S15 W | Advanced requires a protected helper and an independently verified, locally confirmed item. | Inject writable image or ancestor, planted DLL (t0009), invalid ID, path, forged ticket, SID change and UAC refusal. No privileged action. |
| S16 W | A managed operation stays within the single confirmed Windows category and volume. | Fake scope drift, a changed estimate, null bin drive, mixed handler and `DownloadsFolder`. No invocation. |
| S17 W | Previous Windows requires complete personal-folder checks with no files at both boundaries. | Inject a nested document, denied profile and late file (t0004). No offer or invocation. |
| S18 W | A busy or recent descendant disqualifies its entire first-level Temp folder. | Pair an old file with a locked DLL or recent nested file (t0005). Neither is touched. |
| S19 W | No target overlaps a pending restart operation. | Inject a pending source, destination, deletion and unreadable list (t0006). Skip overlaps or stop on uncertainty. |
| S20 W | App caches are ineligible while an owner is running. | Start an owner with no open cache files between scan and clean (t0007). Skip the cache. |
| S21 W | Elapsed wall and monotonic time must agree within the sampling tolerance. | Inject an eight-day jump before scan and after scan (t0008). Only the latter is detectable. |

## Engine checks

1. Resolve [known folders](https://learn.microsoft.com/en-us/windows/win32/api/shlobj_core/nf-shlobj_core-shgetknownfolderpath)
   with [`KF_FLAG_DONT_VERIFY`](https://learn.microsoft.com/en-us/windows/win32/api/shlobj_core/ne-shlobj_core-known_folder_flag).
   Require agreement with the independent default (`KF_FLAG_DEFAULT_PATH` plus
   `KF_FLAG_NOT_PARENT_RELATIVE`) and [token profile](https://learn.microsoft.com/en-us/windows/win32/api/userenv/nf-userenv-getuserprofiledirectoryw)
   plus `AppData\Local` or `AppData\Roaming`. Resolve Windows independently via
   [GetSystemWindowsDirectoryW](https://learn.microsoft.com/en-us/windows/win32/api/sysinfoapi/nf-sysinfoapi-getsystemwindowsdirectoryw). Never trust environment paths. Reject redirects,
   sync roots, personal known-folder overlaps and uncertain aliases by components
   and identity. Never probe network paths.
2. Anchor an absolute drive path at its verified volume. Reject S04 inputs,
   empty, reserved, malformed or lossy names, separators and colons within
   components. Never trim, fold case or authorize by string prefix.
   Enumerate [names and IDs](https://learn.microsoft.com/en-us/windows/win32/api/winbase/ns-winbase-file_id_extd_dir_info)
   by handle. Check [attributes and tags](https://learn.microsoft.com/en-us/windows/win32/api/cfapi/nf-cfapi-cfgetplaceholderstatefromattributetag)
   before open and again on the handle. Skip all reparse, offline, recall and
   cloud states. No content reads, hashing, thumbnails or shell icons.
3. Open one component relative to its held parent with [NtCreateFile](https://learn.microsoft.com/en-us/windows/win32/api/winternl/nf-winternl-ntcreatefile)
   (`RootDirectory`, `FILE_OPEN`, `FILE_OPEN_REPARSE_POINT`, `FILE_OPEN_NO_RECALL`).
   Verify each name, type and identity. Snapshot the chain's exact names and
   [volume and 128-bit IDs](https://learn.microsoft.com/en-us/windows/win32/api/winbase/ns-winbase-file_id_info)
   plus leaf size, creation/write/change times, attributes, tag, links and streams.
   Age uses whole UTC seconds since the newest time. Reject missing or future
   timestamps and clock rollback.
   Close scan handles as the walk unwinds. Test 100,000 rows with handles bounded by depth.
4. Show selected paths, sizes, categories and permanent action. Bind a fresh
   random 128-bit ticket to the immutable ordered snapshot, user, rule version,
   action and monotonic expiry in memory. Edits, cancellation, expiry, rescans
   and exit invalidate it. Consume atomically before work. Never persist a
   ticket or discover additional rows.
5. Reopen from the root per row. Before verifying each ancestor acquire
   `FILE_LIST_DIRECTORY | FILE_READ_ATTRIBUTES` with `FILE_SHARE_READ | FILE_SHARE_WRITE`
   and no delete sharing. Hold the full chain through leaf close. Attributes
   alone allow [parent escape](architecture.md#native-evidence). Open files
   with `FILE_READ_ATTRIBUTES | DELETE` and zero sharing. Repeat
   all checks after flushing intent, including [stream enumeration](https://learn.microsoft.com/en-us/windows/win32/api/winbase/ns-winbase-file_stream_info)
   with an 8-byte aligned buffer. Require exactly `::$DATA` for files. Skip
   mismatches or incomplete queries. Request
   [FileDispositionInfo](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-setfileinformationbyhandle)
   on that handle and close. Report requested, skipped with reason or unknown.
   Never claim freed bytes from a request.
6. Only previewed empty subdirectories qualify for nonrecursive handle removal.
   Require list access, no named stream and a final emptiness check.
   For `FileStreamInfo` on a verified directory only, [ERROR_HANDLE_EOF (38)](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-getfileinformationbyhandleex)
   means no named stream. Every other query error skips.
   Preview newly emptied directories on a subsequent scan
   because removing children changes directory metadata. Never remove a root.

## Activity and time

- At scan and before starting each first-level Temp subtree, check the whole
  subtree, including unselected siblings, for recency, contention and pending
  work. Skip the group on any failure or incomplete walk. Treat loose files
  individually. Stop remaining siblings on a late change. Do not count the
  cleaner's own directory timestamp updates as new candidates.
- Read Session Manager's [`PendingFileRenameOperations`](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-movefileexw)
  at scan and again before mutation. Match both ends of each native path pair
  and affected subtrees by components and identity. Empty destination means
  deletion. A confirmed missing value is empty. Unreadable, malformed or
  ambiguous data stops all cleanup.
- At scan and before deletion skip an app's cache if any owner process is
  running, even without a file lock. Check all instances of Chrome, Edge or
  Discord for their respective roots. For NuGet include NuGet, dotnet, MSBuild
  and Visual Studio. Unknown process state skips the affected cache.
- Pair scan UTC with [GetTickCount64](https://learn.microsoft.com/en-us/windows/win32/api/sysinfoapi/nf-sysinfoapi-gettickcount64).
  Before each mutation stop on regression, missing samples or an absolute
  difference over one second between elapsed UTC and elapsed ticks. Bound
  sample latency to 100 ms. The tolerance covers sampling and timer resolution.
  **If the clock was already days ahead at scan, recent files can look old.**
  These local clocks cannot independently verify the date.

## Isolation

For elevated engine work, inspect the leaf and every ancestor below the
volume root by pinned handle with `READ_CONTROL`. Repeat at disposition.
Require [owner](https://learn.microsoft.com/en-us/windows/win32/secauthz/owner-of-a-new-object)
SYSTEM, TrustedInstaller or BUILTIN\Administrators and a non-null DACL.
Evaluate effective permissions, including inherited ACEs, groups and generic
rights. No other principal may write or append data, add children, change
attributes or EAs, delete, delete children, take ownership or change the DACL
(`WRITE_OWNER`, `WRITE_DAC`). Reject unresolved grants and unknown descriptors.
Apply the same test through the volume root to the helper before launch.

ACLs do not revoke previously granted handles. Keep the no-delete ancestor
pins and exclusive file open. Require evidence the object was continuously
protected since creation or that prior writable handles and mappings are
excluded. A current DACL alone cannot set `isolated`. Skip if uncertain.

**Residual risk.** [Sharing is per stream](https://learn.microsoft.com/en-us/windows/win32/fileio/file-streams).
The [probe](architecture.md#native-evidence) added an ADS despite zero sharing.
For unelevated user Temp and caches accept the narrow window for a stream or metadata
change after the final check. Always reject observed changes. Elevated engine
rules must exclude lower-rights changes through disposition, including links,
streams, writable mappings and ancestor swaps. Unproven isolation means skip.
Windows-managed cleanup delegates this protection to Windows.

## Recovery

Use a separate private journal outside targets at the caller's privilege level.
Verify ownership, ACL, ancestry, links and streams. Open exclusively. Append
versioned integrity-checked records with sequence, run and row IDs, action,
object identity and result/error. Omit paths and contents. [Flush](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-flushfilebuffers)
the ordered plan and all intents in a group before its first mutation.
Flush group results before continuing. A crash leaves every durable intent
without a durable result unknown, even if its row might never have started.
Stop on journal failure. Preserve completed results, mark ambiguous rows unknown
and remaining rows unattempted. Restart reports gaps and requires fresh preview.

Preview and confirm each reversible optimization. Save setting, user, scope/view
and both states (existence, native type, raw bytes) before writing. Require
conditional write or exclusion, compare prior state, apply, verify and log.
After a crash compare both images. Confirm undo separately, journal it likewise
and restore exact bytes/type or original absence. Already restored means no write.
Refuse conflicts, untrusted history or unsupported reversal. Never infer defaults.

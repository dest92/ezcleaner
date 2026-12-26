# Review 0005: corrected cleaner research

Verdict: FAIL
Reviewed-Commit: b33adf564e4d98b50b11eaaa6b55d48b0fb948b7

Re-review, 2026-12-26. Line numbers (L) refer to `docs/research/cleaners.md` at the reviewed
commit. `[L]` is a read-only registry observation on Windows 11 build 26100, under
`HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches`. `[I]` is inference.

All of F1-F18 are closed. The new Advanced tier has open High findings.

## Review 0002 findings

| ID | State | Where the text now answers it |
|----|-------|-------------------------------|
| F1 | Closed | L35-41, L52: known-folder root, mismatch or missing API skips |
| F2 | Closed | L66-71: default location only, skip on override |
| F3 | Closed | L64: VS Code `GPUCache` only |
| F4 | Closed | L53: `iconcache_*.db` removed, evidence labelled |
| F5 | Closed | L111: no raw `ReportQueue` deletion (handler scope is R2) |
| F6 | Closed | L63: `CacheStorage` removed |
| F7 | Closed | L66: `_cacache` only |
| F8 | Closed | L112, L129: `SystemTemp` excluded |
| F9 | Closed | L71, L183: Gradle excluded |
| F10 | Closed | L47-48, L180-183: developer caches off by default |
| F11 | Closed | L65, L131: Teams excluded |
| F12 | Closed | L58-60, L75: marked Winapp2-only, profile enumeration stated |
| F13 | Closed | L42-46: per file, newest time, empty directories only |
| F14 | Closed | L87-90 |
| F15 | Closed | L55-57, L76-78: exact list, NVIDIA page marked unverified |
| F16 | Closed | L110: dumps may hold secrets |
| F17 | Closed | L67 |
| F18 | Closed | L170: unsupported clause removed |

## New findings

| ID | Severity | Line | Finding and required change | Evidence |
|----|----------|------|------------------------------|----------|
| R1 | High | 96-97, 186-187 | "No UAC prompt in v1; admin items appear only if already elevated" contradicts D3, D4 and `safety.md` Advanced: the app stays unelevated and each item starts a single elevated run with a category ID and ticket. As written, a normal launch can never offer them. Adopt D4. | safety-decisions D4; `architecture.md` Advanced boundary at 49924d5 |
| R2 | High | 111 | The `Windows Error Reporting Files` handler removes more than the row suggests: folder `%ALLUSERSPROFILE%\Microsoft\Windows\WER\`, `FileList=*.*`, `Flags=0x7D` (recursive, directories, read-only, system, hidden), so `ReportQueue` goes too, and `PreCleanupString=wermgr.exe -purgestores`. The row says both "never `ReportQueue`" and "prefer the handler". State the handler's whole scope and the extra command; the reach of `-purgestores` is unverified `[I]`. | `[L]`; flag values: https://learn.microsoft.com/en-us/windows/win32/lwef/disk-cleanup |
| R3 | High | 98-112 | The mechanisms are not implementable or supported as cited. None of the fetched cited pages names "Windows Update Cleanup", "Delivery Optimization Files", "Windows Error Reporting Files" or the two dump handlers. The update handler's key is `Update Cleanup` `[L]`, not the name in the row, and `Previous Installations` is never named. `IEmptyVolumeCache` is not specified; Settings and Storage Sense screens are not something the app can call per item, and Storage Sense also handles the Recycle Bin and temp files. `Previous Installations` registers no folder list (`RemoveUninstall=1`, `SetupPrevInst=1`), so its exact scope is unknown `[I]`. Name each handler key, the interface, and mark scope `[U]` until a VM run. | `[L]`; [4], [5], [8], [49]; https://support.microsoft.com/en-us/windows/experience/storage-filemanagement/manage-drive-space-with-storage-sense |
| R4 | High | 105-112 | Offering "Disk Cleanup" without limits invites `cleanmgr /sageset` and `/sagerun`. `/sageset:n` writes `StateFlagsNNNN` to every `VolumeCaches` subkey in HKLM, and `/sagerun` runs the selected profile on all drives. Forbid `cleanmgr` and these writes; require the in-process handler for one volume. The D3 ban on the `DownloadsFolder` handler is also missing. | [4] Disk Cleanup handler page, `StateFlags`; https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cleanmgr |
| R5 | High | 108 | Prefetch proposes spawning PowerShell `Remove-Item ...\*.pf`. D3 and `safety.md` require our handle-based engine and the grammar `^[A-Z0-9][A-Z0-9_. -]*-[0-9A-F]{8}\.pf$`; the elevated run accepts no commands. [46] is generic and does not mention Prefetch. [47] is an XP-era employee blog, not current documentation. | [46], https://learn.microsoft.com/en-us/archive/blogs/ryanmy/misinformation-and-the-the-prefetch-flag |
| R6 | Medium | 110 | Minidump handler scope is understated: `%WINDIR%\Minidump`, `*.dmp`, `Flags=0x27D`, which is recursive and also removes matching directories with their contents. The memory dump handler (`0x23C`) takes every top-level `%WINDIR%\*.dmp`, not only `Memory.dmp`. | `[L]`; [4] flags |
| R7 | Medium | 106 | The loss is not the required one. D3: "Installed updates may no longer be removable"; the row ties that only to `/ResetBase`, and nothing shows what the `Update Cleanup` handler keeps. "Downloaded update content" is not supported by [8], which speaks of previous component versions. DISM is also an external command in the elevated run. | https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/clean-up-the-winsxs-folder?view=windows-11 |
| R8 | Medium | 112 | The `Temporary Files` handler list is incomplete. Besides user Temp, Windows Temp, logs and `SystemTemp` it covers `Microsoft\Windows\TaskManager\LiveKernelDumps`, `ProgramData\Microsoft\WDF` and `HiveUpload`, and uses `LastAccess=7`. Do not list it as this row's mechanism; `safety.md` excludes it. | `[L]` |
| R9 | Low | 107, 109, 111 | Not in the cited source: inaccessible drives are skipped and no elevation is needed ([11], [12]); the Delivery Optimization folder is ACL-restricted and locked ([7]); `ReportQueue` holds unsent reports ([10], [14]). Mark `[I]` or cite. | [7], [10], [11], [12], [14] |
| R10 | Medium | 50-71, 105-112, 173-190 | The research and `safety.md` disagree on what ships (table below). Pick one list and make both say it. | `docs/safety.md` at 49924d5 |

## Contradictions with `docs/safety.md` at 49924d5

| Topic | Research | Safety contract |
|-------|----------|-----------------|
| Elevation | Already elevated only | Single elevated run on demand (R1) |
| Temp root | Also needs a `GetTempPath2W` match; no Temp without the API | Known-folder agreement checks only |
| Browsers | Chrome, Edge, Brave, Firefox; all `Profile *`; three cache folders | Chrome and Edge, `Default\Cache\Cache_Data` only |
| Apps | Discord (three folders), Slack, VS Code | Discord `GPUCache` only |
| Shaders | D3D, NVIDIA, AMD | `D3DSCache` only |
| Thumbnails | Also `IconCache.db` | `thumbcache_*` grammar only |
| Developer | npm, pip, Cargo, NuGet, all off by default | NuGet `v3-cache` in Main at age 0 |
| Prefetch | PowerShell, `*.pf` | Engine, strict name grammar |
| Dumps | Also user `CrashDumps` by hand | System handlers only |
| WER | Raw `ReportArchive`/`Temp` allowed after VM check | Handler only |

`safety.md` itself lists the WER handler without its scope, so R2 applies to it too.

D3 otherwise holds: items are opt-in with separate confirmation, the Recycle Bin uses
`SHEmptyRecycleBinW`, `/ResetBase` is rejected and the never-offered list matches.

## Commands and environment

- `git diff --stat 74bc2d7 b33adf5`: research and review 0002 only.
- Sources [1], [4]-[8], [10]-[13], [43]-[50], [55] fetched or reused; searched for the claims
  above. Registry values read with `Get-Item`. No handler, `cleanmgr`, DISM or cleanup ran.
- `just check-all` was not rerun: only Markdown changed since review 0002, where it exited 0.
- While fetching, a failed `cd` saved 13 downloaded pages in this worktree and a stray command
  created an empty `.worktrees/_vc.ps1`. Both were removed before this commit.

## Pending evidence

VM runs for the real scope of each handler and `wermgr -purgestores`. No deletion code exists,
so no regression can run yet.

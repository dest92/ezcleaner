# What a 100% safe Windows cleaner may do

Research for ezcleaner, 2026-12-26 (revised after review 0005). Scope: what may be deleted on a
live Windows 10/11 machine without risking user data, bootability, rollback, or updates. This
is read-only research: no cleanup tool, handler, `cleanmgr`, or DISM command was run.

**Shipping scope.** `docs/safety.md` at commit
`4fecbec1fe9f7d1c5d89f5e234b14dcfe27167a1` is the single source of v1. Every row below is marked
**v1** (exactly that list) or **candidate** (not shipped, waiting for `docs/advanced.md` and a
VM where applicable). Nothing outside that commit's `safety.md` is proposed for v1.

Deletion follows `safety.md`: exact scope, verified known folders, no environment overrides,
no reparse-point following, no profile-wide/fuzzy rules, skip on any failed check. Evidence
tags: **[O]** official Microsoft/vendor documentation; **[S]** secondary source; **[W]**
Winapp2-only; **[U]** unverified until disposable-VM testing; **[I]** inference; **[L]**
read-only registry observation on Windows 11 10.0.26100 under
`HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches` (no URL).

## 0. Prior-art lessons

- **BleachBit / Winapp2 / CleanerML**: broad wildcard rules (`*Cache*`, `*.sqlite-wal`) explain
  real data loss [14][25][26][36]. Copy exact safety scopes, never the rule language.
- **Windows Disk Cleanup / Storage Sense / PC Manager**: built-in cleanup is category-based,
  age-gated and uses OS handlers [1][2][4][5][6][39]. Copy age gating, not one-click
  "select all" or command-line profile writes.
- **czkawka / Krokiet**: scan-first, user-selects findings, no network [40]. Good interaction
  model; not an allowlisted cache-cleaner spec.
- **privacy.sexy / Optimizer**: transparent script collections, but hundreds of
  registry/service/policy changes [41][42]; outside this cleaner scope.

## 1. Shipped v1 scope (exactly `docs/safety.md`)

### 1.1 Main button

Main is unelevated and works only on the interactive user's verified LocalAppData (`L`) or
RoamingAppData (`R`); known-folder agreement checks come from `safety.md` (no extra
`GetTempPath2W` gate). Skip busy files and active app owners. Age follows `safety.md`: whole UTC
seconds since the newest timestamp. Developer items are off by default.

| # | Tier | Category | Exact scope + rule | Min age | Recreates / cost | Evidence / missing evidence | Src |
|---|------|----------|--------------------|---------|------------------|-----------------------------|-----|
| M1 | **v1** | User Temp | Everything below `L\Temp`, including subdirectories. Temp is cleaned in groups: one direct child of `L\Temp` and everything below it. Any skipped descendant, or one created, written or changed within 7 days, disqualifies the whole group; pending-restart overlaps skip Temp groups per `safety.md`. | 7 days | Apps may recreate; old temporary work is permanently lost. | Scope and group rule fixed by `safety.md`; Microsoft's 7-day temp rule [1]. **No** `GetTempPath2W` match requirement in v1. | [1] |
| M2 | **v1** | Browser | Only `L\Google\Chrome\User Data\Default\Cache\Cache_Data` and `L\Microsoft\Edge\User Data\Default\Cache\Cache_Data`; owners not running. | 0 | Slower first loads / re-download. | Scope fixed by `safety.md`. Vendor docs give only the user-data root [15]; exact cache-dir evidence is Winapp2-only [W][14] and needs VM confirmation `[U]`. No other profiles or cache dirs in v1. | [14][15] |
| M3 | **v1** | App | Only `R\Discord\GPUCache`; Discord not running. | 0 | UI assets re-downloaded. | Scope fixed by `safety.md`; Winapp2-only path [W][14], VM confirmation `[U]`. | [14] |
| M4 | **v1** | Shader | Only `L\D3DSCache`; skip busy files. | 0 | Shaders recompile; first-run stutter. | Scope fixed by `safety.md`; Winapp2-only path [W][14], VM confirmation `[U]`. | [14] |
| M5 | **v1** | Thumbnails | Only direct children of `L\Microsoft\Windows\Explorer` matching `^thumbcache_[a-z0-9_]+\.db$`; skip busy files. | 0 | Explorer regenerates thumbnails; slower first view. | Scope fixed by `safety.md`; Wikipedia describes `thumbcache_*.db` [38], VM confirmation `[U]`. No `IconCache.db` in v1. | [38] |
| M6 | **v1** | Developer (off by default) | Only `L\NuGet\v3-cache`; owners `nuget.exe`, `dotnet.exe`, `MSBuild.exe`, `devenv.exe` not running. | 0 | NuGet re-fetches (entries typically expire after 30 min). | Scope and off-by-default rule fixed by `safety.md`; Microsoft documents default path and 30-minute expiry [21]. | [21] |

### 1.2 Advanced candidates (not v1; need `docs/advanced.md` and a VM)

These items are **candidate** only. v1 is unelevated and never runs them. `docs/advanced.md` at
the pinned commit is not approved: each item waits for that document and a disposable VM to
prove its scope. Any elevated item would need the protected, separately installed helper in
`docs/advanced.md`/`docs/architecture.md` (S15), not an in-app elevated run; its only input is
an item ID and ticket, and it takes its own local confirmation. Candidate mechanism: no
PowerShell, `cleanmgr`, DISM, external commands or `StateFlags*` writes. Never broaden scope on
failure. For handlers and the Recycle Bin, preview one category on one volume with the warning
**"Windows decides the final contents. Files added after preview may be lost."** Handlers are
invoked in process, for one volume, only by their `VolumeCaches` key via the
`IEmptyVolumeCache` interface [4][57]. Handler display names/registration vary by build and
**scope not proven in a VM is `[U]`**; no handler has been run for this research.

| # | Tier | Item | Warning shown before confirmation | Mechanism / exact registration `[L]` | Scope evidence and gaps | Src |
|---|------|------|-----------------------------------|--------------------------------------|-------------------------|-----|
| A1 | candidate | Previous Windows (`Windows.old`) | "You can no longer go back to the previous version and may lose files outside the personal folders we checked." | `VolumeCaches\Previous Installations` via `IEmptyVolumeCache`; registered CLSID `{84e04a55-2d42-4909-86e3-62fd11483e8b}`, `RemoveUninstall=1`, `SetupPrevInst=1`; no `Folder`/`FileList`. | Waiting for `docs/advanced.md` and a VM. Exact handler scope unknown `[I]`; scope **`[U]` until VM run**. Subject to the refusal check below at both offer and pre-invocation. | [4][57] |
| A2 | candidate | Windows Update leftovers | "Installed updates may no longer be removable." | `VolumeCaches\Update Cleanup` via `IEmptyVolumeCache`; registered CLSID `{606B3777-3051-401F-974A-E66ACA82A3A3}`; no `Folder`/`FileList`. Never `/ResetBase`, DISM, `cleanmgr`, or external commands. | Waiting for `docs/advanced.md` and a VM. Nothing in the cited material proves what this handler keeps or removes; scope and actual loss **`[U]`** until VM run. Microsoft's WinSxS docs describe component-version cleanup but not this handler [8]. | [4][8][57] |
| A3 | candidate | Delivery Optimization | "Windows downloads the files again if needed." | `VolumeCaches\Delivery Optimization Files` via `IEmptyVolumeCache`; registered CLSID `{4057C1AD-A51F-40BB-B960-22888CEB9812}`, `Flags=128`; no `Folder`/`FileList`. No PowerShell/cmdlet. | Waiting for `docs/advanced.md` and a VM. Handler scope is **`[U]`** until VM run. Raw cache path is documented [7] but is never deleted directly by the app. The documented PowerShell cmdlet [45] is not used; the candidate mechanism is the in-process handler only. | [4][7][45][57] |
| A4 | candidate | Prefetch | "Apps may open slower until Windows rebuilds the cache." | Our handle-based engine; direct children of `%WINDIR%\Prefetch` matching `^[A-Z0-9][A-Z0-9_. -]*-[0-9A-F]{8}\.pf$` only. No handler, no PowerShell, no `Remove-Item`. | Waiting for `docs/advanced.md` and a VM. Strict name grammar and engine-only mechanism are fixed by `docs/advanced.md`; exact directory/grammar behavior on current builds **`[U]`** until VM run. | — |
| A5 | candidate | Recycle Bin | "Those files cannot be recovered." | `SHQueryRecycleBinW` preview, then `SHEmptyRecycleBinW` for **one explicit drive and the same user**; never walk `$Recycle.Bin`. The `VolumeCaches\Recycle Bin` key exists (`PluginType=2` `[L]`) but is not used. | Waiting for `docs/advanced.md` and a VM. Shell API docs define query/empty parameters and `NULL` all-drives behavior [11][12]; per-drive/same-user and skip-on-failure are `docs/advanced.md`/engine rules. Any elevated route requires the protected helper; API-specific elevation behavior is `[U]`. | [11][12][23] |
| A6 | candidate | Memory dumps | "Every top-level `%WINDIR%\*.dmp` file is lost." | `VolumeCaches\System error memory dump files` via `IEmptyVolumeCache`; registered DataDrivenCleaner CLSID `{C0E13E61-0CC6-11d1-BBB6-0060978B2AE6}`, `Folder=%WINDIR%`, `FileList=*.dmp`, `Flags=572 (0x23C)`. | Waiting for `docs/advanced.md` and a VM. Handler takes every top-level `%WINDIR%\*.dmp`, not only `Memory.dmp`; no recursive subdirectory bit. Exact behavior of all flag bits/scope **`[U]`** until VM run. | [4][48][55][57] |
| A7 | candidate | Minidumps | "Matching `*.dmp` files and directories under `%WINDIR%\Minidump` are lost recursively, including directory contents." | `VolumeCaches\System error minidump files` via `IEmptyVolumeCache`; registered DataDrivenCleaner CLSID `{C0E13E61-0CC6-11d1-BBB6-0060978B2AE6}`, `Folder=%WINDIR%\Minidump`, `FileList=*.dmp`, `Flags=637 (0x27D)`. | Waiting for `docs/advanced.md` and a VM. `Flags` includes recursive/directory removal bits; recursive scope **`[U]`** until VM run. | [4][48][57] |
| A8 | candidate | Windows Temp | "Temporary diagnostics are lost." | Our handle-based engine; verified `Windows\Temp` only, 7-day per-file rule. **Not** the `Temporary Files` handler. | Waiting for `docs/advanced.md` and a VM. Excludes `SystemTemp`, `Windows\Logs`, `System32\LogFiles`, Task Manager `LiveKernelDumps`, `ProgramData\Microsoft\WDF` and `HiveUpload` that the OS `Temporary Files` handler covers `[L]`. Exact Windows Temp verification/path is engine/`docs/advanced.md`; VM run `[U]`. | [1][L] |

**Previous Windows refusal (A1).** Before offering and again immediately before invocation,
enumerate every profile under `Windows.old\Users` read-only. Recursively inspect Documents,
Pictures, Desktop, Videos, Music, Downloads and OneDrive (including account variants), using
the same no-follow and no-recall walk. Any file, ambiguous entry, link, inaccessible path or
incomplete check blocks the item: report where files were found or which path could not be
checked. Only a complete listing proves absence. No override. The check cannot see files stored
elsewhere [56]. Refuse while personal files exist under `Windows.old\Users`, or whenever that
check cannot be completed. This is candidate work for `docs/advanced.md` (S17) and a VM.

**Handler evidence rule.** A1, A2, A3, A6 and A7 are candidate registered `IEmptyVolumeCache`
handlers under their named `VolumeCaches` keys. Until `docs/advanced.md` is approved and a
disposable VM proves each handler's full scope and effects, all remain `[U]`; no handler is
invoked in research. Never use `cleanmgr`, `/sageset`, `/sagerun`, `StateFlags*` registry
writes, DISM, or external cleanup commands, and never offer `DownloadsFolder` (banned by name
in `safety.md`; key exists with `Folder=C:\Users\<user>\Downloads` `[L]`).

## 2. Candidate catalog (not shipped; evidence lacking)

None of these is in `safety.md`; all are marked **candidate** and wait for `docs/advanced.md`
and a disposable VM before they can leave this section. Developer candidates remain off by
default everywhere.

| Category | Tier | Proposed scope / mechanism | Missing evidence (why not v1) | Src |
|----------|------|----------------------------|------------------------------|-----|
| Icon cache | candidate | `L\IconCache.db` (top-level file only). | Not in `safety.md`; Winapp2-only path [W], no vendor/Microsoft confirmation `[U]`. | [14] |
| Other browser caches/profiles | candidate | Brave `cache`; Firefox `Profiles\*\cache2`; Chrome/Edge `Profile *` and `Code Cache`/`GPUCache`. | Not in `safety.md`; vendor sources give only user-data roots/third-party; Winapp2-only cache dirs `[U]`; need VM ownership/profile tests. | [14][15][16] |
| Other app caches | candidate | Discord `Cache`/`Code Cache`/PTB/Canary; Slack `Cache`/`Code Cache`/`GPUCache`; VS Code `GPUCache`; classic Teams caches. | Not in `safety.md`; Winapp2-only paths `[U]`; Teams classic EOL and new Teams unverified [53]; need VM owner/path checks. | [14][53][54] |
| NVIDIA / AMD / Intel shader caches | candidate | `L\NVIDIA\DXCache`/`GLCache`, `R\NVIDIA\ComputeCache`, `L\AMD\DxCache`/`VkCache`, Intel ShaderCache paths. | Not in `safety.md`; all Winapp2-only [W], NVIDIA page 403/unverified `[U]`, VM tests missing. | [14][17] |
| Developer caches beyond NuGet HTTP | candidate | npm `L\npm-cache\_cacache`; pip `L\pip\Cache`; Cargo `registry\cache`/`src`/`git\db`; NuGet `global-packages`; Gradle `caches`. | Safety ships only NuGet `v3-cache`; npm/pip/Cargo paths/tool overrides need VM/evidence; stale/offline/removed-upstream dependencies and tool locks; Gradle manages its own caches [20][22]. All off by default. | [18][19][20][21][22][51][52] |
| User CrashDumps | candidate | `L\CrashDumps` direct `*.dmp` only. | Not in `safety.md`; user LocalDumps has no documented cleanup handler [9][10]; dumps may hold sensitive memory; no handler/VM scope or age evidence. | [9][10][55] |
| Windows Error Reporting handler | candidate | `VolumeCaches\Windows Error Reporting Files` via `IEmptyVolumeCache`/DataDrivenCleaner `{C0E13E61-0CC6-11d1-BBB6-0060978B2AE6}`: `Folder=%PROGRAMDATA%\Microsoft\Windows\WER\` (`C:\ProgramData\Microsoft\Windows\WER\` `[L]`), `FileList=*.*`, `Flags=125 (0x7D)` = recursive/read-only/system/hidden/dirs + no-show-if-zero; `PreCleanupString=wermgr.exe -purgestores`. | **Not shipped.** Handler is recursive and removes `ReportQueue` too; `wermgr.exe -purgestores` reach is unknown `[I]`/`[U]`. Needs disposable VM verification of whole scope and pre-cleanup command before any consideration. Never delete raw WER paths, especially `ReportQueue`, by hand. | [4][10][14][37][L] |
| Temporary Files handler | candidate | `VolumeCaches\Temporary Files` via `IEmptyVolumeCache`/CLSID `{0B2C35D2-C8BC-4470-BFC0-D6BB1235E5CE}`: `Folder` = user `L\Temp`, `C:\Windows\Temp`, `C:\Windows\Logs`, `C:\Windows\System32\LogFiles`, `C:\Windows\SystemTemp`, `L\Microsoft\Windows\TaskManager\LiveKernelDumps`, `C:\ProgramData\Microsoft\WDF`, `C:\ProgramData\Microsoft\Windows\HiveUpload`; `FileList=*.*`, `Flags=65 (0x41)` recursive+remove dirs, `LastAccess=7`. | **Not shipped** and expressly excluded by `safety.md`; handler spans far more than Windows Temp and includes user Temp/SystemTemp/diagnostics. Scope `[U]`; never use it for a "Windows Temp only" item. | [4][L] |

Notes:

- **Browser data is never a candidate**: never touch cookies, history, passwords, bookmarks,
  sessions, `Web Data`, `Login Data`, `Network\Cookies`, `places.sqlite`, `cookies.sqlite`,
  `key4.db`, `logins.json`, or `*.sqlite-shm`/`*.sqlite-wal`; CCleaner wiped Firefox extension
  settings using those SQLite files [26]. No profile roots, no `Service Worker\CacheStorage`
  (app script/offline data) [54].
- **Temp root**: v1 uses only `safety.md`'s verified known-folder agreement for `L\Temp`/`R`;
  no environment/TMP/TEMP/USERPROFILE override is a deletion root. The previous research
  requirement to additionally match `GetTempPath2W` is not part of v1 (`safety.md` does not
  require it). [3]
- **Thumbnails**: only the grammar `^thumbcache_[a-z0-9_]+\.db$` direct children; no
  `IconCache.db`, no `iconcache_*.db`, no handler fallback in v1.
- **Developer off by default**: NuGet `v3-cache` is the only shipped developer item and remains
  off by default; all npm/pip/Cargo/NuGet-global/Gradle items are candidate-only.
- **`Temporary Files` and WER handlers** are listed only as candidates; no raw `ReportArchive`,
  `Temp`, `ReportQueue`, `WER` or `$Recycle.Bin` traversal is allowed.

## 3. Never touch / never offer

| Target | Reason |
|--------|--------|
| Registry cleaning | Microsoft policy: risk exceeds benefit [29]. |
| Raw `%WINDIR%\WinSxS` or `%WINDIR%\Installer` deletion | WinSxS deletion can prevent booting/updating [8]; Installer is the MSI/patch repair cache `[I]`. |
| System Restore / Volume Shadow Copies / `System Volume Information` | Destroys rollback/backup history; not recoverable `[I]`. |
| Event logs (`%WINDIR%\System32\winevt\Logs`) and `.etl` traces | Security/audit/forensic evidence; never `[I]`. |
| Personal folders: Downloads, Desktop, Documents, Pictures, Videos, OneDrive | User files. Windows 10 1809 Disk Cleanup exposed Downloads and users lost files when selecting all [28]; Storage Sense Downloads cleanup is opt-in and not our default [6]. |
| `VolumeCaches\DownloadsFolder` handler | **Banned by name** in `safety.md`; observed with user Downloads folder [L]. Never invoke, never write `StateFlags` for it. |
| `cleanmgr`, `/sageset`, `/sagerun`, `StateFlags*` writes, DISM, PowerShell, external cleanup commands | `docs/advanced.md` boundary: elevated items require the protected helper taking only item ID/ticket and invoking named in-process handler/engine/Shell API; `cleanmgr` profiles write `StateFlagsNNNN` to every `VolumeCaches` subkey and run all drives [1][2][4]. |
| `%WINDIR%\System32`, `SysWOW64`, `WinNT`, boot/EFI/Recovery | OS binaries/boot chain; deletion can make Windows unbootable `[I]`. |
| `SoftwareDistribution\DataStore`, entire `SoftwareDistribution`, `catroot2` | Servicing database; only Microsoft's troubleshooting reset stops services/touches it [13]. Never raw-delete update store; the `Update Cleanup` handler is only an advanced candidate. |
| Browser profile data and SQLite sidecars | User data; CCleaner incident [26]. |
| `pagefile.sys`, `swapfile.sys`, `hiberfil.sys` | System-managed virtual memory/hibernation; disabling page file risks commit-limit crashes and breaks dumps [35]. |
| Windows Defender quarantine / antivirus state | Security recovery data; deleting weakens protection `[I]`. |
| Program Files / ProgramData unknown caches | No documented owner/recreate guarantee; only exact allowlists `[I]`. |
| `%WINDIR%\SystemTemp`, `Windows\Logs`, `System32\LogFiles`, TaskManager LiveKernelDumps, WDF, HiveUpload | `SystemTemp` inaccessible to non-SYSTEM [3]; `Temporary Files` handler covers these outside v1 `[L]`. Never include. |
| User Temp via env/TMP/TEMP/profile/Windows/drive root | Environment overrides and non-LocalAppData roots are never deletion roots; fail closed `[I]`. |
| WER raw paths / `ReportQueue` / `$Recycle.Bin` traversal | WER handler candidate unresolved; raw `ReportQueue` in-flight reports `[I]`; BleachBit followed a reparse point in `$Recycle.Bin` and erased ~700 GB [23]. |
| Teams (classic/new), Gradle whole cache, NuGet global packages in v1 | Classic Teams EOL 2025-07-01 [53], new paths unverified `[U]`; Gradle manages caches [22]; NuGet global packages require metadata ordering/restore [21]. |

## 4. Optimizations (candidate only; not in `docs/safety.md`)

| Optimization | Tier | Change / save to undo | Missing evidence |
|--------------|------|-----------------------|------------------|
| Disable startup apps (StartupApproved) | candidate | Write disabled marker; save exact REG_BINARY blob or absence; restore/delete. | Not in `safety.md`; exact 12-byte timestamp layout `[U]` [31][32]; needs product/VM approval. |
| Change active power plan | candidate | `powercfg /setactive`; save previous GUID; restore. | Not in `safety.md`; requires shell command/API choice, VM checks [30]. |
| Visual effects / animations | candidate | Save `VisualFXSetting`, `UserPreferencesMask` and transparency value; restore exact/absent. | Not in `safety.md`; Performance Options full write set undocumented `[U]` [33]. |

**Snake oil rejected:** registry cleaning [29]; RAM/working-set boosters [34] `[I]`; disabling
page file [35] `[I]`; manual WinSxS deletion [8]; Prefetch "boosters" (Prefetch is only an
advanced candidate in `docs/advanced.md` under the strict grammar/warning).

## 5. Real incidents and lessons

| Incident | Cause | Lesson for ezcleaner | Src |
|----------|-------|----------------------|-----|
| BleachBit "Empty recycle bin" erased ~700 GB of `D:` (2017) | Followed a reparse point/junction inside `$Recycle.Bin`; user killed it after 700 GB | Never traverse reparse points; use one-drive Shell API and preview | [23] |
| BleachBit 4.6.0 deleted Desktop files without preview (2024) | Root cause unclear; fixed in 5.0.2-dev with safety tests | No profile traversal; preview must match deletion; fail closed | [24] |
| BleachBit 4.4.2 reportedly wiped Chrome plugins/bookmarks | User report, not reproduced `[U]` | Never delete profile roots/wildcards; cache allowlist only | [25] |
| CCleaner wiped Firefox extension settings (2020) | Treated live `*.sqlite-shm`/`*.sqlite-wal` as cache | SQLite sidecars are data; directory+type allowlist | [26] |
| Windows 10 1809 Disk Cleanup Downloads deletion | Entry unchecked by default; users selecting all lost Downloads | Never include personal folders; no select-all; exact paths | [28] |
| CCleaner 2017 build-server compromise | Build modified to ship backdoor; ~2.27M affected | Stay offline; no auto-updater/network; minimal supply chain | [27] |

## 6. Remaining evidence needed before implementation

- **Advanced candidates (`[U]`):** all wait for `docs/advanced.md` approval and a disposable VM;
  then each named `VolumeCaches` key via `IEmptyVolumeCache` on one volume:
  `Previous Installations` (with S17 refusal), `Update Cleanup` (warning/loss and exact deletions),
  `Delivery Optimization Files`, `System error memory dump files`, `System error minidump files`;
  plus `Windows Error Reporting Files`/`wermgr -purgestores` and `Temporary Files` only if ever
  proposed.
- **Engine/preview:** verify all v1 Main scopes, owner checks, Temp group/pending-restart rules,
  skip-on-failure behavior, and ticket/advanced-helper boundaries per `docs/advanced.md`.
- **No handler or cleanup was run in this research**; `docs/safety.md` at the pinned commit
  remains the sole v1 shipping list and no v1 expansion is requested.

## Sources

1. Microsoft Learn, `cleanmgr` — https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cleanmgr
2. Microsoft Learn, "Automating Disk Cleanup tool" — https://learn.microsoft.com/en-us/troubleshoot/windows-server/backup-and-storage/automating-disk-cleanup-tool
3. Microsoft Learn, `GetTempPath2W` — https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-gettemppath2w
4. Microsoft Learn, "Creating a Disk Cleanup Handler" — https://learn.microsoft.com/en-us/windows/win32/lwef/disk-cleanup
5. Microsoft Support, "Free up drive space in Windows" — https://support.microsoft.com/en-us/windows/experience/storage-filemanagement/free-up-drive-space-in-windows
6. Microsoft Learn, "Configure Storage Sense in Windows" — https://learn.microsoft.com/en-us/windows/configuration/storage/storage-sense
7. Microsoft Learn, "How Delivery Optimization works" — https://learn.microsoft.com/en-us/windows/deployment/do/delivery-optimization-workflow
8. Microsoft Learn, "Clean Up the WinSxS Folder" — https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/clean-up-the-winsxs-folder?view=windows-11
9. Microsoft Learn, "Collecting User-Mode Dumps" — https://learn.microsoft.com/en-us/windows/win32/wer/collecting-user-mode-dumps
10. Microsoft Learn, "WER Settings" — https://learn.microsoft.com/en-us/windows/win32/wer/wer-settings
11. Microsoft Learn, `SHQueryRecycleBinW` — https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shqueryrecyclebinw
12. Microsoft Learn, `SHEmptyRecycleBinW` — https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shemptyrecyclebinw
13. Microsoft Learn, "Additional resources for Windows Update" — https://learn.microsoft.com/en-us/troubleshoot/windows-client/installing-updates-features-roles/additional-resources-for-windows-update
14. MoscaDotTo/Winapp2, `Winapp2.ini` — https://github.com/MoscaDotTo/Winapp2/blob/master/Winapp2.ini
15. Chromium docs, "User Data Directory" — https://chromium.googlesource.com/chromium/src/+/main/docs/user_data_dir.md
16. ForensicArtifacts, "Mozilla Firefox disk cache" — https://github.com/ForensicArtifacts/artifacts-kb/blob/main/docs/sources/webbrowser/FirefoxCache.md
17. NVIDIA, "Deleting NVIDIA Shader Cache files" — https://nvidia.custhelp.com/app/answers/detail/a_id/5735/~/deleting-nvidia-shader-cache-files
18. npm Docs, "Folders" — https://docs.npmjs.com/cli/v11/configuring-npm/folders
19. pip Documentation, "Caching" — https://pip.pypa.io/en/stable/topics/caching/
20. The Cargo Book, "Cargo Home" — https://doc.rust-lang.org/cargo/guide/cargo-home.html
21. Microsoft Learn, "How to manage the global packages, HTTP cache, temp folders in NuGet" — https://learn.microsoft.com/en-us/nuget/consume-packages/managing-the-global-packages-and-cache-folders
22. Gradle User Manual, "Gradle-managed Directories and Caches" — https://docs.gradle.org/current/userguide/directory_layout.html
23. BleachBit Launchpad bug #1735411 — https://bugs.launchpad.net/bleachbit/+bug/1735411
24. BleachBit issue #1702 — https://github.com/bleachbit/bleachbit/issues/1702
25. BleachBit issue #1382 — https://github.com/bleachbit/bleachbit/issues/1382
26. gHacks, "CCleaner wipes Firefox extension settings by default" — https://www.ghacks.net/2020/08/03/firefox-users-beware-ccleaner-wipes-firefox-extension-settings-by-default/
27. Avast Blog, "Update to the CCleaner 5.33.6162 Security Incident" — https://blog.avast.com/update-to-the-ccleaner-5.33.6162-security-incident
28. BleepingComputer, "PSA: Disk Cleanup Cleans Downloads Folder in Windows 10 October 2018 Update" — https://www.bleepingcomputer.com/news/microsoft/psa-disk-cleanup-cleans-downloads-folder-in-windows-10-october-2018-update/
29. Microsoft Q&A, "Registry Cleaner" (quotes KB2563254 policy) — https://learn.microsoft.com/en-us/answers/questions/3781929/registry-cleaner
30. Microsoft Learn, "Powercfg command-line options" — https://learn.microsoft.com/en-us/windows-hardware/design/device-experiences/powercfg-command-line-options
31. Windows Incident Response, "StartupApproved\\Run, pt II" — http://windowsir.blogspot.com/2022/07/startupapprovedrun-pt-ii.html
32. Renényffenegger notes, `StartupApproved\Run` — https://renenyffenegger.ch/notes/Windows/registry/tree/HKEY_CURRENT_USER/Software/Microsoft/Windows/CurrentVersion/Explorer/StartupApproved/Run/index
33. Windows Registry Reference, `VisualFXSetting` — https://windowsregistryreference.miraheze.org/wiki/VisualFXSetting
34. Microsoft Learn, `SetProcessWorkingSetSizeEx` — https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-setprocessworkingsetsizeex
35. Microsoft Learn, "Introduction to the page file" — https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/introduction-to-the-page-file
36. BleachBit Documentation, "Finding files to delete" — https://docs.bleachbit.org/cml/finding-files-to-delete/
37. Microsoft Q&A, "What is C:\ProgramData\Microsoft\Windows\WER\ReportArchive?" — https://learn.microsoft.com/en-us/answers/questions/4135625/what-is-c-programdatamicrosoftwindowswerreportarch
38. Wikipedia, "Windows thumbnail cache" — https://en.wikipedia.org/wiki/Windows_thumbnail_cache
39. Microsoft PC Manager — https://pcmanager.microsoft.com/en-us
40. qarmin/czkawka (Krokiet) README — https://github.com/qarmin/czkawka/blob/master/README.md
41. undergroundwires/privacy.sexy README — https://github.com/undergroundwires/privacy.sexy/blob/master/README.md
42. hellzerg/Optimizer README — https://github.com/hellzerg/optimizer/blob/master/README.md
45. Microsoft Learn, `Delete-DeliveryOptimizationCache` — https://learn.microsoft.com/en-us/powershell/module/deliveryoptimization/delete-deliveryoptimizationcache
48. Microsoft Learn, "Read small memory dump files" — https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/read-small-memory-dump-file
51. npm Docs, `npm cache` (`_cacache`, default path) — https://docs.npmjs.com/cli/v11/commands/npm-cache
52. npm Docs, `npx` — https://docs.npmjs.com/cli/v11/commands/npx
53. Microsoft Learn, "End of availability for classic Teams client" — https://learn.microsoft.com/en-us/microsoftteams/teams-classic-client-end-of-availability
54. MDN, `CacheStorage` — https://developer.mozilla.org/en-US/docs/Web/API/CacheStorage
55. Microsoft Learn, "Configure system failure and recovery options" — https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/configure-system-failure-and-recovery-options
56. Microsoft Support, "Retrieve files from the Windows.old folder after a Windows upgrade" — https://support.microsoft.com/en-us/windows/deployment/install-upgrade/retrieve-files-from-the-windows-old-folder-after-a-windows-upgrade
57. Microsoft Learn, `IEmptyVolumeCache` — https://learn.microsoft.com/en-us/windows/win32/api/emptyvc/nn-emptyvc-iemptyvolumecache

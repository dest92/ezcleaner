# What a 100% safe Windows cleaner may do

Research for ezcleaner, 2026-12-26. Scope: what may be deleted or optimized on a live
Windows 10/11 machine without risking user data, bootability, or updates. All paths must be
resolved through known folders or environment variables at runtime; never hardcode a user
name or assume the system drive is `C:`. Deletion is always an exact allowlist: unknown path,
reparse point, junction, symlink, or failed check means **skip**.

Evidence policy: `[n]` is a URL in **Sources**. Facts come from documented behaviour; fields
such as "Close", "Cost", and the final risk rating are engineering judgement unless a source
supports them. `[I]` marks inference and `[U]` unverified/needs VM testing.

## 0. Prior-art lessons

- **BleachBit / Winapp2 / CleanerML**: flexible XML/INI rules show how varied app data is, but
  broad wildcards (`*Cache*`, `*.sqlite-wal`) are how cleaners delete real data [14][25][26][36].
- **Windows Disk Cleanup / Storage Sense / PC Manager**: first-party cleanup is category-based,
  age-gated, and opt-in for personal folders; PC Manager adds one-click "boost"/storage cleanup
  [1][2][5][6][39]. Copy the age gating and category ownership, not one-click "select all".
- **czkawka / Krokiet**: finder first (duplicates, temp files, big files, disk usage), no network,
  user selects results; useful scan-first/offline model, but it is not an allowlisted cache cleaner
  [40].
- **privacy.sexy**: transparent generated scripts and revert claims, but its hundreds of tweaks are
  mostly registry/service/policy changes for privacy, not disposable cache files [41]. **Optimizer**
  goes further (services, telemetry, Windows Update, registry, startup, hosts, cleanup), which
  conflicts with our minimal, reversible, no-service-change rules [42].

## 1. Candidate catalog

Risk keys: **safe** = no user data, recreated automatically or diagnostic-only; **ask** =
explicit opt-in/confirmation because data or rollback is lost; **never** = not safe for an
allowlist cleaner. "Close" means the process must not hold handles; locked files are skipped,
never forced (Microsoft's own Disk Cleanup handlers operate per handler with a last-access
age and say only "extremely safe" files may be cleaned without user review [4]).

| # | Category | Exact path(s) (known folder / env var) | Recreates | Cost of deleting | Admin | Close | Min age | Risk | Src |
|---|----------|----------------------------------------|-----------|------------------|-------|-------|---------|------|-----|
| 1 | User temp | `%TEMP%` from `GetTempPath2W` (usually `%LOCALAPPDATA%\Temp`); files/dirs inside it only | Next app run | Temp files in use break apps; old installers/logs are lost | No | Apps holding files (skip locked) | 7d | safe | [1][3][14] |
| 2 | Windows temp | `%WINDIR%\Temp`; `%WINDIR%\SystemTemp` (SYSTEM temp [3]) | Next app/service run | Same as user temp; system installers may use it | Yes | System processes (skip locked) | 7d | safe (admin) | [1][3][14] |
| 3 | Thumbnail / icon cache | `%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db`, `iconcache_*.db`; `%LOCALAPPDATA%\IconCache.db` | Explorer regenerates on view | Slower first thumbnail/icon render | No | `explorer.exe` (locks DBs) | 0 | safe | [5][14][38] |
| 4 | Direct3D shader cache | `%LOCALAPPDATA%\D3DSCache`; `%WINDIR%\System32\config\systemprofile\AppData\Local\D3DSCache` (admin) | Next 3D app launch | First-run shader compile stutter | User: No; system: Yes | Games/3D apps | 0 | safe (user path) | [14] |
| 5 | NVIDIA shader cache | `%LOCALAPPDATA%\NVIDIA\DXCache`, `GLCache`; `%APPDATA%\NVIDIA\ComputeCache`; `%LOCALAPPDATA%\NVIDIA Corporation\NV_Cache` | Next game/3D app launch | First-run stutter; recompiles shaders | No | Games/GPU apps | 0 | safe | [14][17] |
| 6 | AMD shader cache | `%LOCALAPPDATA%\AMD\DxCache`, `GLCache`, `VkCache` (Winapp2: `%LocalAppData%\AMD\*Cache`, `vkcache`) | Next game/3D app launch | First-run stutter; recompiles shaders | No | Games/GPU apps | 0 | safe | [14] |
| 7 | Intel shader cache | `%USERPROFILE%\AppData\LocalLow\Intel\ShaderCache`; `%PROGRAMDATA%\Intel\ShaderCache`; service-profile copies | Next game/3D app launch | First-run stutter | ProgramData: Yes | Games/GPU apps | 0 | safe (user path) | [14] |
| 8 | Chrome cache | `%LOCALAPPDATA%\Google\Chrome\User Data\<Profile>\Cache\Cache_Data`, `Code Cache`, `GPUCache` | Next page load | Slower first loads; offline pages gone | No | `chrome.exe` (all profiles) | 0 | safe | [14][15] |
| 9 | Edge cache | `%LOCALAPPDATA%\Microsoft\Edge\User Data\<Profile>\Cache\Cache_Data`, `Code Cache`, `GPUCache` | Next page load | Slower first loads | No | `msedge.exe` | 0 | safe | [14][15] |
| 10 | Firefox cache | `%LOCALAPPDATA%\Mozilla\Firefox\Profiles\<profile>\cache2` | Next page load | Slower first loads | No | `firefox.exe` | 0 | safe | [14][16] |
| 11 | Brave cache | `%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data\<Profile>\Cache\Cache_Data`, `Code Cache`, `GPUCache` | Next page load | Slower first loads | No | `brave.exe` | 0 | safe | [14][15] |
| 12 | Crash dumps (user) | `%LOCALAPPDATA%\CrashDumps` (LocalDumps default; service profiles under `%WINDIR%\ServiceProfiles` / `System32\config\systemprofile`) | Only new crashes | Crash diagnostics lost; no user data | No (user); Yes (service) | None; skip active dumps | 7d [I] | safe | [9][10] |
| 13 | WER reports | `%PROGRAMDATA%\Microsoft\Windows\WER\ReportArchive`, `ReportQueue`, `Temp`; per-user WER folders if present [U] | New reports only | Support/forensic diagnostics lost | Yes | None; skip active reports | 7d [I] | safe | [10][14][37] |
| 14 | Delivery Optimization cache | `%SYSTEMDRIVE%\Windows\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache` | Next update/app download | Re-download from CDN; may re-share with peers; default expiry is 3 days [7] | Yes | None ideally; avoid during active update | 3d | safe (admin) | [7] |
| 15 | Windows Update leftovers | `%WINDIR%\SoftwareDistribution\Download`; superseded components in WinSxS | Next update/scan; WinSxS via Windows cleanup | Stopping/renaming store is a troubleshooting reset, not a cleaner; can break pending updates; raw deletion is **never** [13]; WinSxS raw deletion can prevent boot/update [8] | Yes | `wuauserv` only for Microsoft's reset procedure | n/a | never (use OS cleanup) | [8][13] |
| 16 | Recycle Bin | `$Recycle.Bin` per drive; access only through `SHQueryRecycleBinW` / `SHEmptyRecycleBinW` | Nothing — holding area | Permanent loss of user-deleted files; never walk `$Recycle.Bin` (reparse-point bug deleted ~700 GB [23]) | No for own bin | None | 30d if ever [I] | ask | [11][12][23] |
| 17 | Discord cache | `%APPDATA%\Discord\Cache`, `Code Cache`, `GPUCache` (also `DiscordPTB`, `DiscordCanary` if present) | Next launch | Re-downloads images/UI assets | No | `Discord.exe` | 0 | safe | [14] |
| 18 | Slack cache | `%APPDATA%\Slack\Cache`, `Code Cache`, `GPUCache`, `Service Worker\CacheStorage` | Next launch | Re-downloads workspace assets | No | `slack.exe` | 0 | safe | [14] |
| 19 | Teams cache (classic) | `%APPDATA%\Microsoft\Teams\Cache`, `Code Cache`, `GPUCache`; `%APPDATA%\Microsoft\Teams\Default\Cache`, `Code Cache`, `GPUCache` | Next launch | Re-downloads assets; sign-in state is not touched | No | `Teams.exe` | 0 | safe (classic only) | [14] |
| 20 | VS Code cache | `%APPDATA%\Code\GPUCache`; Chromium cache dirs `Cache`, `Code Cache` nearby [U] | Next launch | Re-downloads/recompiles UI cache only | No | `Code.exe` | 0 | safe | [14] |
| 21 | npm cache | `%LOCALAPPDATA%\npm-cache` (or `npm config get cache`; `NPM_CONFIG_CACHE` overrides) | Next `npm install` | Offline installs fail until re-downloaded; slower installs | No | `node.exe`/npm processes | 0 | safe | [18] |
| 22 | pip cache | `%LOCALAPPDATA%\pip\Cache` (or `pip cache dir`; respects `XDG_CACHE_HOME`) | Next `pip install` | Re-download/rebuild wheels; slower installs | No | Python/pip processes | 0 | safe | [19] |
| 23 | Cargo cache | `%USERPROFILE%\.cargo\registry\cache`, `registry\src`, `git\db` (or `%CARGO_HOME%`; never delete `config.toml`, `credentials.toml`, `bin`) | Next build/downloads sources | Re-downloads crates/git repos; slower builds | No | `cargo.exe`/`rustc.exe` | 0 | safe | [20] |
| 24 | NuGet HTTP cache | `%LOCALAPPDATA%\NuGet\v3-cache` (override `NUGET_HTTP_CACHE_PATH`; command `dotnet nuget locals http-cache --clear`) | Next restore | Re-fetches feeds; entries expire ~30 min anyway | No | `dotnet`/`msbuild`/VS | 0 | safe | [21] |
| 25 | NuGet global packages | `%USERPROFILE%\.nuget\packages` (override `NUGET_PACKAGES`) | Next restore re-downloads | Projects need restore; Microsoft warns custom cleanup must handle `.nupkg.metadata` and locks | No | `dotnet`/`msbuild`/VS | n/a | ask | [21] |
| 26 | Gradle caches | `%USERPROFILE%\.gradle\caches` (`modules-2`, `build-cache-1`, `transforms-*`, version dirs); `%GRADLE_USER_HOME%` overrides | Next build resolves/downloads | Slower builds/re-download; Gradle already cleans caches periodically (7d created/build, 30d downloaded) | No | Gradle daemon / `java.exe` | 0 (auto-clean 7/30d) | safe | [22] |

Notes and explicit limits:

- Browser rows mean **cache directories only**. Never touch cookies, history, passwords, bookmarks,
  sessions, `Web Data`, `Login Data`, `Network\Cookies`, `places.sqlite`, `cookies.sqlite`, `key4.db`,
  `logins.json`, or any `*.sqlite-shm` / `*.sqlite-wal` file; CCleaner deleted Firefox extension data by
  matching those SQLite files as cache [26]. Winapp2's broad `*Cache*` / `Service Worker` rules are a
  warning, not a spec: copy only the exact directories above [14][36].
- Firefox profile data is under `%APPDATA%\Mozilla\Firefox\Profiles\<profile>` while version-2 cache is
  under `%LOCALAPPDATA%` [16]; never delete the profile root. Chrome user data root is documented [15].
- New Microsoft Teams (MSIX) cache paths were not verified in this pass; do not guess them. Classic
  Teams is covered; new Teams stays out until a VM check proves exact paths [U].
- `%SYSTEMDRIVE%\Windows\ServiceProfiles\...\DeliveryOptimization\Cache` is admin-owned; Microsoft's
  default cache is 20% of disk and expires after 3 days [7], so built-in Storage Sense/Disk Cleanup is
  preferable to raw traversal.
- Windows Update leftovers: `SoftwareDistribution\Download` is documented only inside Microsoft's
  troubleshooting reset (stop `wuauserv`, rename/delete) [13]. Prefer built-in Disk Cleanup "Windows
  Update Cleanup" or `DISM /online /Cleanup-Image /StartComponentCleanup`; `/ResetBase` is irreversible
  because installed updates can no longer be uninstalled [8]. Never delete WinSxS directly.
- For WER and LocalDumps, Microsoft documents the LocalDumps default folder `%LOCALAPPDATA%\CrashDumps`,
  max 10 dumps, and WER archive/queue limits (defaults 1000/50) [9][10]; the ProgramData report paths
  are from Winapp2 and a Microsoft Q&A [14][37].
- The catalog was informed by CleanerML's guidance that Windows app data lives in `%APPDATA%` /
  `%LOCALAPPDATA%` and must be discovered by exercising the app, not guessed [36].

## 2. Never touch

| Target | Reason |
|--------|--------|
| `%WINDIR%\Prefetch` | OS-managed launch optimization, not a temp cache; not offered by Disk Cleanup/Storage Sense; deleting yields little space and can slow launches [I][1][5][6]. |
| `%WINDIR%\WinSxS` | Microsoft: deleting files/folder "may severely damage your system" and prevent boot/update; use DISM/cleanup only [8]. |
| `%WINDIR%\Installer` | MSI/patch cache needed to repair, update, and uninstall applications; deleting breaks servicing [I]. |
| Registry (any "cleaning") | Microsoft's policy: risk of removing needed entries exceeds any benefit; registry cleaners are not supported [29]. |
| Downloads, Desktop, Documents, Pictures, Videos, OneDrive | User files. Windows 10 1809 added a Disk Cleanup/compatibility "Downloads" option; users who checked everything lost personal files [28]. Storage Sense Downloads cleanup is opt-in with a day threshold, not our default [6]. |
| `%WINDIR%\System32`, `SysWOW64`, `WinNT`, boot/EFI/Recovery | OS binaries and boot chain; deletion makes Windows unbootable [I]. |
| Event logs (`%WINDIR%\System32\winevt\Logs`) and Event Tracing `.etl` files | Security/audit/forensic evidence; small space; never [I]. |
| Windows Update `DataStore`, entire `SoftwareDistribution`, `catroot2` | Servicing database; only Microsoft's reset procedure touches these with services stopped [13]. |
| System Restore / Volume Shadow Copies / `System Volume Information` | Recovery is irreversible to recreate; deleting shadows destroys rollback and backup history [I]. |
| `Windows.old` | Provides rollback to the previous Windows version; Microsoft warns deletion cannot be undone and removes rollback [5]. |
| Recycle Bin raw traversal (`$Recycle.Bin`) | Reparse points/junctions inside led BleachBit to delete ~700 GB of `D:\` [23]; use Shell APIs and explicit confirmation [11][12]. |
| Browser profile data (cookies, history, passwords, bookmarks, sessions, SQLite WAL/SHM) | User data; CCleaner wiped Firefox extension settings by deleting `.sqlite-shm`/`.sqlite-wal` as cache [26]. |
| `pagefile.sys`, `swapfile.sys`, `hiberfil.sys` | System-managed virtual memory/hibernation; disabling page file can cause freezing/crashing when commit limit is hit and breaks crash dumps [35]. |
| Windows Defender quarantine / antivirus state | Security recovery data; deleting weakens protection and may break detection history [I]. |
| Program Files / ProgramData unknown caches | No documented owner or recreate guarantee; only allowlist known app cache subdirectories [I]. |
| `C:\Windows\Temp` files newer than 7 days / locked files | Microsoft's own guidance says delete temp files not modified for over a week [1][2]. |

## 3. Optimizations that are useful and fully reversible

| Optimization | Change | Save to undo | Restore | Verdict |
|--------------|--------|--------------|---------|---------|
| Disable startup apps (Task Manager mechanism) | For `HKCU`/`HKLM\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run` (also `Run32`, `StartupFolder`), write a disabled marker for the named value; never delete the app's `Run` entry. State is the first DWORD: `02`/`06` = enabled, others = disabled; Task Manager/Settings write a timestamp-like blob [31][32]. | The exact existing `REG_BINARY` blob per value name, or record "absent". | Write back the exact saved bytes; if it was absent, delete the value. Verify exact 12-byte layout and timestamp bytes on a VM before enabling (`[U]` for timestamp semantics). | Useful, low risk: avoids app launch/handles; reversible. Skip security/input/GPU drivers. |
| Change active power plan | `powercfg /setactive <scheme_GUID>`. Read current with `powercfg /getactivescheme` (or `PowerGetActiveScheme`). | Previous active scheme GUID. Do not edit/delete schemes; do not touch hidden settings unless every value and default is saved. | `powercfg /setactive <previous_GUID>` [30]. | Useful on laptops/desktops; small, reversible. Never force high performance on battery without opt-in. |
| Visual effects / animations | Preset "Adjust for best performance" (`VisualFXSetting=2`) and/or transparency off. | Exact `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects\VisualFXSetting` DWORD and `HKCU\Control Panel\Desktop\UserPreferencesMask` binary; if transparent toggle is used, also `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize\EnableTransparency` DWORD. Record absence too. | Restore exact values (delete values that were absent); sign out/restart to apply. Microsoft does not document the full set written by the Performance Options UI; only ship after VM diff proves our writes (`[U]`) [33]. | Useful on low-end/remote sessions; cosmetic and user-visible. Defer until VM test. |

Do **not** do: service/startup-task disabling, scheduled-task editing, driver updates, network/TCP
"tweaks", Defender/Windows Update disabling, telemetry blockers, or registry cleaning. They either
cause security/servicing risk or are not reversible with an exact saved state [29].

### Snake oil we reject

- **Registry cleaning**: Microsoft does not support it; risk of removing a needed entry outweighs
  any benefit [29]. The KB link (`KB2563254`) now redirects to the support home from this
  environment; the quoted policy is mirrored in Microsoft Q&A [29].
- **RAM cleaners / "empty working set" boosters**: `EmptyWorkingSet`/`SetProcessWorkingSetSizeEx`
  just remove resident pages from a process working set [34]. The OS already trims working sets
  under memory pressure; forcing it makes pages fault back from disk/compressed memory, so there is
  no durable speedup and it can hurt other apps [I]. Reject.
- **Disabling the page file**: Microsoft documents the page file extends the system commit limit
  and backs crash dumps; hitting the commit limit can freeze/crash the system [35]. No performance
  gain on modern systems [I]. Reject.
- **Manual WinSxS deletion / "shrink WinSxS" scripts**: Microsoft explicitly warns it can prevent
  booting and updating; only built-in DISM/cleanup should manage it [8]. Reject.
- **Prefetch cleaners, "disk speed" registry packs, driver updater bundles**: no documented safe
  gain and they add an update/network/servicing dependency; Prefetch is OS-managed [I][1][5][6].

## 4. Real incidents and lessons

Rows 1–5 describe data loss or deletion incidents; row 6 is a supply-chain compromise included
because it shapes our no-network/no-updater rule. Row 3 is a user report that was not reproduced.

| Incident | Cause | Lesson for ezcleaner | Src |
|----------|-------|----------------------|-----|
| BleachBit "Empty recycle bin" erased ~700 GB of a fixed NTFS `D:` partition (2017, Windows 10) | Cleaner followed a reparse point/junction inside `$Recycle.Bin` and deleted the link target; user killed it after 700 GB | Never traverse reparse points/symlinks/junctions; delete links only, and use Shell APIs for Recycle Bin; preview must match deletion | [23] |
| BleachBit 4.6.0 deleted Desktop files/folders without showing them in preview (2024) | Root cause unclear; maintainer fixed in 5.0.2-dev and added safety regression tests | No directory traversal from a profile root; test preview == deletion; fail closed on unknown paths | [24] |
| User reported BleachBit 4.4.2 wiped Chrome plugins, extensions, and bookmarks | User report, not reproduced `[U]`; user says standard options only; maintainer notes standard options should not delete them | Never delete profile roots or wildcard `*Cache*`; allowlist exact cache subdirectories and never touch `Web Data`/`Login Data` | [25] |
| CCleaner wiped Firefox extension settings (Firefox 79+, 2020) | CCleaner matched `*.sqlite-shm` and `*.sqlite-wal` as "cache" and deleted them; they are live SQLite sync/WAL data | Extension-wide rules are unsafe; allowlist directories and file types; SQLite sidecars are data | [26] |
| Windows 10 1809 Disk Cleanup added a Downloads cleanup entry; users who selected all options lost Downloads | New category was unchecked by default, but users accustomed to accepting defaults selected it anyway; Microsoft later heard the feedback | Never include personal folders; do not offer "select all"; show exact paths/items and default off | [28] |
| CCleaner 2017 build-server compromise (5.33.6162, 32-bit/cloud) | Attackers modified the build to ship a backdoor; ~2.27M affected, discovered after ~4 weeks | ezcleaner must stay offline, no auto-updater/network, reproducible/minimal supply chain | [27] |

## 5. Recommended minimal v1 (8 categories)

Ordered by value versus risk; all are `safe` and non-destructive. Categories requiring admin
(7, 8) are only shown when the process is already elevated; v1 does not request elevation.

1. **User temp** — `%TEMP%`, files/dirs older than 7 days, skip locked/reparse points. Highest
   space recovered for almost zero risk [1][3].
2. **Browser caches** — Chrome, Edge, Firefox, Brave: exact `Cache\Cache_Data`, `Code Cache`,
   `GPUCache`, or `cache2` only; browsers closed. Never cookies/history/passwords [14][15][16][26].
3. **Developer caches** — npm, pip, Cargo registry/git cache, NuGet `v3-cache`, Gradle `caches`;
   query tool-specific env overrides. Exclude NuGet `global-packages` (ask) [18][19][20][21][22].
4. **App caches** — Discord, Slack, classic Teams, VS Code: exact `Cache`/`Code Cache`/`GPUCache`
   dirs; apps closed. Exclude new Teams until verified [14].
5. **Shader caches** — D3DSCache and per-user NVIDIA/AMD/Intel shader caches; games/3D apps closed.
   Small but safe; first launch recompiles shaders [14][17].
6. **Thumbnail/icon cache** — `thumbcache_*.db`, `iconcache_*.db`, `IconCache.db`; Explorer closed
   or skip locked. Low value but trivially safe [5][14][38].
7. **Windows temp (admin)** — `%WINDIR%\Temp` and `%WINDIR%\SystemTemp`, age ≥7d, skip locked.
   Same safety rule as user temp [1][3].
8. **Crash dumps + WER (age ≥7d)** — user `%LOCALAPPDATA%\CrashDumps`; admin WER `ReportArchive`/
   `ReportQueue`/`Temp` if elevated. Diagnostic only, never user data [9][10][14].

Deferred on purpose: Recycle Bin emptying (**ask**, explicit confirmation, Shell API only),
Delivery Optimization and Windows Update cleanup (use built-in Storage Sense/Disk Cleanup/DISM
rather than raw traversal), NuGet global packages (**ask**), new Teams cache (unverified), visual
effects (wait for VM verification), and every item in **Never touch**.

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
23. BleachBit Launchpad bug #1735411, "Empty recycle bin feature erased all files on a partition" — https://bugs.launchpad.net/bleachbit/+bug/1735411
24. BleachBit issue #1702, "Files and folders on desktop deleted" — https://github.com/bleachbit/bleachbit/issues/1702
25. BleachBit issue #1382, "BleachBit-4.4.2 deleted ALL my plugins & extensions in Chrome" — https://github.com/bleachbit/bleachbit/issues/1382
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
36. BleachBit Documentation, "Finding files to delete" (CleanerML) — https://docs.bleachbit.org/cml/finding-files-to-delete/
37. Microsoft Q&A, "What is C:\ProgramData\Microsoft\Windows\WER\ReportArchive?" — https://learn.microsoft.com/en-us/answers/questions/4135625/what-is-c-programdatamicrosoftwindowswerreportarch
38. Wikipedia, "Windows thumbnail cache" — https://en.wikipedia.org/wiki/Windows_thumbnail_cache
39. Microsoft PC Manager — https://pcmanager.microsoft.com/en-us
40. qarmin/czkawka (Krokiet) README — https://github.com/qarmin/czkawka/blob/master/README.md
41. undergroundwires/privacy.sexy README — https://github.com/undergroundwires/privacy.sexy/blob/master/README.md
42. hellzerg/Optimizer README — https://github.com/hellzerg/optimizer/blob/master/README.md

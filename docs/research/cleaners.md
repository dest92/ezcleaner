# What a 100% safe Windows cleaner may do

Research for ezcleaner, 2026-12-26 (revised after review 0002). Scope: what may be deleted or
optimized on a live Windows 10/11 machine without risking user data, bootability, rollback, or
updates. This is read-only research: no cleanup tool (Disk Cleanup, DISM, cleanmgr, etc.) was run.

Deletion is always an exact allowlist: unknown path, reparse point, junction, symlink, or
failed check means **skip**. All roots come from known folders or fixed system locations; never
use environment/tool overrides as deletion roots, and never hardcode a user name or assume the
system drive is `C:`.

Evidence tags: **[O]** official Microsoft/vendor documentation names the path or behaviour;
**[S]** secondary source (not the vendor); **[W]** Winapp2-only path/rule — needs a disposable-VM
check before shipping; **[U]** unverified; **[I]** inference; **[L]** read-only local registry
observation on Windows 11 10.0.26100 (no URL). Every external fact has a `[n]` URL in **Sources**.

## 0. Prior-art lessons

- **BleachBit / Winapp2 / CleanerML**: broad wildcard rules (`*Cache*`, `*.sqlite-wal`) explain
  real data loss [14][25][26][36]. Copy only exact paths, not the rule language.
- **Windows Disk Cleanup / Storage Sense / PC Manager**: built-in cleanup is category-based,
  age-gated, and uses OS handlers for system items; PC Manager adds one-click boost/storage
  cleanup [1][2][4][5][6][39]. Copy handlers and age gating, never one-click "select all".
- **czkawka / Krokiet**: scan-first, user-selects findings, no network [40]. Good interaction
  model; not an allowlisted cache-cleaner spec.
- **privacy.sexy**: transparent generated scripts and reversible claims, but hundreds of
  registry/service/policy tweaks rather than cache files [41]. **Optimizer** goes further
  (services, telemetry, Windows Update, registry, startup, hosts, cleanup), which conflicts
  with our minimal, reversible, no-service-change rules [42].

## 1. Standard catalog

Resolution and age rules (apply to every row):

- **Known-folder roots only.** Use `SHGetKnownFolderPath` (`FOLDERID_LocalAppData`,
  `FOLDERID_RoamingAppData`, `FOLDERID_Profile`) and append the fixed suffix. If an environment
  variable or tool override would point elsewhere, skip the category and tell the user; never
  pass the override into deletion.
- **Root safety check.** Reject a root that is a drive root, user-profile root, Windows
  directory, or that has a reparse point in the root or any ancestor. Also skip any candidate
  that is itself a reparse point (never follow it).
- **Age is per file.** For each file use `max(CreationTime, LastWriteTime)`; this prevents an
  old extracted/copied file with a preserved mtime from being deleted before 7 days after its
  copy. Only files meeting the age threshold are candidates; delete only empty directories
  afterward, never recursively delete a directory tree. This is our policy `[I]`; Microsoft's
  Disk Cleanup documents the 7-day Temporary Files rule [1].
- "Close" means stop/skip locked handles; never force-close apps. "Developer" rows are off by
  default, use default paths only, and skip if the default is overridden (product decision).

| # | Category | Exact path + rule | Evidence | Recreates / cost | Admin | Close | Age | Tier | Src |
|---|----------|-------------------|----------|------------------|-------|-------|-----|------|-----|
| 1 | User temp | `<LocalAppData>\Temp` only. Dynamically load `GetTempPath2W`; if its result differs from this root, skip and tell the user; if `GetTempPath2W` is unavailable, skip (fail closed). | Policy + [O] docs for env order/limitations | Next app run / temp work in use fails; old logs/installers gone | No | Apps holding files (skip locked) | 7d | default v1 | [1][3] |
| 2 | Thumbnail cache | `%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db` (top-level files; Wikipedia only, VM check) and `%LOCALAPPDATA%\IconCache.db` (Winapp2-only, VM check). **No `iconcache_*.db`** (unsupported). | [S] / [W] | Explorer regenerates / slower first thumbnail/icon render | No | `explorer.exe` | 0 | default v1 after VM check; Disk Cleanup `Thumbnails` handler is alternative [5] | [5][14][38] |
| 3 | Direct3D shader cache | `%LOCALAPPDATA%\D3DSCache` only. Do not include `System32\config\systemprofile` copy in v1. | [W] | Next 3D launch / first-run compile stutter | No | Games/3D apps | 0 | default v1 after VM check | [14] |
| 4 | NVIDIA shader cache | `%LOCALAPPDATA%\NVIDIA\DXCache`, `%LOCALAPPDATA%\NVIDIA\GLCache`, `%APPDATA%\NVIDIA\ComputeCache`; `NV_Cache` stays catalog-only/not v1 (absent on review machine, Winapp2-only). | [W]; [17] returned 403, unverified `[U]` | Next launch / recompiles shaders | No | Games/GPU apps | 0 | default v1 after VM check | [14][17] |
| 5 | AMD shader cache | `%LOCALAPPDATA%\AMD\DxCache`, `%LOCALAPPDATA%\AMD\VkCache` in v1; `GLCache` catalog-only pending VM (absent on review machine). All are Winapp2-only. | [W] | Next launch / recompiles shaders | No | Games/GPU apps | 0 | default v1 after VM check | [14] |
| 6 | Intel shader cache | `%USERPROFILE%\AppData\LocalLow\Intel\ShaderCache`; `%PROGRAMDATA%\Intel\ShaderCache` (admin); service-profile copies. Not in v1. | [W] | Next launch / first-run stutter | ProgramData: Yes | Games/GPU apps | 0 | catalog only | [14] |
| 7 | Chrome cache | `%LOCALAPPDATA%\Google\Chrome\User Data\<Profile>\Cache\Cache_Data`, `Code Cache`, `GPUCache` only. Enumerate `<Profile>` as exact child dirs named `Default` or matching `Profile *` (case-insensitive), no reparse points; never other dirs. Cache names are Winapp2-only. | Root [O]; cache dirs [W] | Next page load / slower first loads | No | `chrome.exe` (all profiles) | 0 | default v1 after VM check | [14][15] |
| 8 | Edge cache | `%LOCALAPPDATA%\Microsoft\Edge\User Data\<Profile>\Cache\Cache_Data`, `Code Cache`, `GPUCache`; same profile enumeration. | Root layout [O] for Chromium; cache dirs [W] | Next page load | No | `msedge.exe` | 0 | default v1 after VM check | [14][15] |
| 9 | Brave cache | `%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data\<Profile>\Cache\Cache_Data`, `Code Cache`, `GPUCache`; same profile enumeration. | Root layout [O] for Chromium; cache dirs [W] | Next page load | No | `brave.exe` | 0 | default v1 after VM check | [14][15] |
| 10 | Firefox cache | `%LOCALAPPDATA%\Mozilla\Firefox\Profiles\<profile>\cache2`; enumerate profile dirs under that parent, no reparse points. Never delete the profile root under `%APPDATA%`. | [S] ForensicArtifacts; not Mozilla docs | Next page load | No | `firefox.exe` | 0 | default v1 after VM check | [16] |
| 11 | Discord cache | `%APPDATA%\Discord\Cache`, `Code Cache`, `GPUCache` (and `DiscordPTB`/`DiscordCanary` variants if present). Winapp2-only. | [W] | Next launch | No | `Discord.exe` | 0 | default v1 after VM check | [14] |
| 12 | Slack cache | `%APPDATA%\Slack\Cache`, `Code Cache`, `GPUCache` only. **No `Service Worker\CacheStorage`** — Cache Storage is app script data and may back offline use [54]. Winapp2-only. | [W] | Next launch | No | `slack.exe` | 0 | default v1 after VM check | [14][54] |
| 13 | VS Code cache | `%APPDATA%\Code\GPUCache` only (Winapp2-only). **Remove `Cache` and `Code Cache`** — unsupported by Winapp2 or a vendor. | [W] | Next launch | No | `Code.exe` | 0 | default v1 after VM check | [14] |
| 14 | Teams | **Excluded.** Classic Teams reached end of availability 2025-07-01; new Teams MSIX cache paths are unverified. | [O] EOL; [U] new paths | — | — | — | — | not offered | [53] |
| 15 | npm cache | `%LOCALAPPDATA%\npm-cache\_cacache` **only**. Never the `npm-cache` root; `_npx` runs packages and may be in use [52]. Default only: skip if `NPM_CONFIG_CACHE`/`npm_config_cache` set or reported cache directory differs. | [O] npm cache default and `_cacache` [51]; folders [18] | Next install / offline installs fail, slower installs | No | node/npm processes | 0 (HTTP cache) | developer, off by default; skip on override | [18][51][52] |
| 16 | pip cache | `%LOCALAPPDATA%\pip\Cache` default only; skip if `PIP_CACHE_DIR` set or `pip cache dir` differs (never use command output as root). `XDG_CACHE_HOME` is documented for Linux/macOS, not Windows. | [O] | Next install / re-download, locally built wheels may need toolchain | No | Python/pip processes | 30d `[I]` | developer, off by default; skip on override | [19] |
| 17 | Cargo cache | `%USERPROFILE%\.cargo\registry\cache`, `registry\src`, `git\db` default only; never `config.toml`, `credentials.toml`, `.crates*.json`, `bin`; skip if `CARGO_HOME` set. Cargo calls structure unstable. | [O] | Next build / re-download; offline or removed upstream deps fail | No | cargo/rustc | 30d `[I]` | developer, off by default; skip on override | [20] |
| 18 | NuGet HTTP cache | `%LOCALAPPDATA%\NuGet\v3-cache` default only; skip if `NUGET_HTTP_CACHE_PATH` set. Prefer `dotnet nuget locals http-cache --clear`. | [O] | Next restore / re-fetch (entries expire ~30 min anyway) | No | dotnet/msbuild/VS | 0 (HTTP cache) | developer, off by default; skip on override | [21] |
| 19 | NuGet global packages | `%USERPROFILE%\.nuget\packages`; default only; **not v1**, `ask` if ever. Microsoft warns custom cleanup must delete `.nupkg.metadata` first and handle locks. | [O] | Next restore / re-download; project restore required | No | dotnet/msbuild/VS | n/a | excluded (`ask` only) | [21] |
| 20 | Gradle caches | `%USERPROFILE%\.gradle\caches`; skip if `GRADLE_USER_HOME` set. **Not safe at age 0**: Gradle tracks cache retention (7/30 days) and may hold locks; do not ship in v1. | [O] Gradle manages cleanup | Next build / re-download; offline builds may fail | No | Gradle daemon/java | n/a | excluded (`ask` only if ever) | [22] |

Notes on the standard catalog:

- All **[W]** paths (rows 2–13, 15–18 cache layouts) need a disposable-VM check before shipping;
  they are implementation details, not vendor promises. The v1 shader list is exactly rows 3–5
  (`D3DSCache`, `NVIDIA\DXCache`, `NVIDIA\GLCache`, `NVIDIA\ComputeCache`, `AMD\DxCache`,
  `AMD\VkCache`); Intel and service-profile paths are excluded.
- Browser rows mean cache directories only. Never touch cookies, history, passwords, bookmarks,
  sessions, `Web Data`, `Login Data`, `Network\Cookies`, `places.sqlite`, `cookies.sqlite`,
  `key4.db`, `logins.json`, or any `*.sqlite-shm` / `*.sqlite-wal`; CCleaner deleted Firefox
  extension settings by treating those SQLite files as cache [26]. Never delete profile roots;
  Winapp2's broad `*Cache*` / `Service Worker` rules are not copied [14][36].
- Firefox version-2 cache is under `%LOCALAPPDATA%` while profile data is under `%APPDATA%` [16].
  Chromium's user-data root is documented [15]; cache subdirectory names are Winapp2-only [14].
- New Teams cache paths are unverified; classic Teams is EOL [53]. Do not guess new paths.
- `GetTempPath2W` requires Windows 11 build 22000 / Windows Server 2022 or Windows 10 1607+
  only with the March 2025 updates; dynamically resolve it (`GetProcAddress`) and fail closed
  (skip temp and explain) if unavailable. The documented env order (`TMP`, `TEMP`, `USERPROFILE`,
  Windows dir) and symlink preservation are why env values are not deletion roots [3].
- Developer caches are off by default. For non-HTTP developer caches, age does not make
  unavailable upstream/private dependencies reappear; warnings and opt-in are mandatory.

## 2. Advanced tier (never preselected, one confirmation each)

Rules: each item is a separate opt-in action; no "select all", no preselected checkbox, no UAC
prompt in v1 (admin items appear only when the process is already elevated). Preview states
exactly what is lost and whether it returns. Prefer the official Microsoft mechanism below;
raw paths are handled only where explicitly allowed. Handler registration/display labels vary
by Windows build; local read-only registry inspection `[L]` found the handler keys named below,
but target builds need verification `[U]`. All URL references are in **Sources**.

| Item | What the user loses | Recreated? | Admin | Official Microsoft mechanism + docs | Raw path policy / exact scope |
|------|---------------------|------------|-------|--------------------------------------|-------------------------------|
| **Windows.old** | Ability to roll back to the previous Windows version; the previous install, apps, settings, and files inside `Windows.old`. Deletion cannot be undone. | No (unless another upgrade). | Yes [43] | Settings > System > Storage > Temporary files / Cleanup recommendations "Previous version of Windows"/"Previous Windows installation(s)", backed by the cleanup handler / Storage Sense [43][44][50]; cleanup-handler framework [4]. | Never delete `Windows.old` by hand: it contains rollback state and user data with special ACLs/reparse points; use only the OS cleanup handler/Storage Sense flow [43][44][5]. |
| **Windows Update leftovers** | Downloaded update content and superseded component versions are removed immediately instead of after the 30-day grace period; rollback to those superseded components is lost. **Never use `/ResetBase`**: it also prevents uninstalling existing updates [8]. | No (new updates re-download; future updates create new data). | Yes [8] | Disk Cleanup "Windows Update Cleanup" cleanup handler via Storage Sense/Cleanup recommendations/Disk Cleanup [4][5][49]; or elevated `Dism.exe /Online /Cleanup-Image /StartComponentCleanup` without `/ResetBase` [8]. | Never delete `%WINDIR%\SoftwareDistribution\Download` or the entire `SoftwareDistribution` by hand: pending/in-flight updates and the servicing database live there; Microsoft uses a stop-services reset only for troubleshooting [13]. Never delete WinSxS by hand [8]. |
| **Delivery Optimization** | Cached Delivery Optimization files and associated persisted cache state; default cmdlet keeps pinned files. Deletion cannot be undone [45]. No personal files are involved. | Yes, next update/app download re-downloads; peer-sharing cache refills. | Yes (elevated PowerShell) [45] | `Delete-DeliveryOptimizationCache` cmdlet (default preserves pinned; don't pass `-IncludePinnedFiles`) [45]; or Disk Cleanup "Delivery Optimization Files" cleanup handler via Cleanup recommendations/Disk Cleanup [5][7]. | Never delete the raw cache path by hand: `%SYSTEMDRIVE%\Windows\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache` is service-owned, ACL-restricted, locked, and holds pinned/service state [7]. Cache expires after 3 days by default [7]. |
| **Prefetch (`*.pf` only)** | Prefetch trace files (`*.pf`) that hint which pages to preload; no user files. Periodic clearing is discouraged by Microsoft because it temporarily slows app launches [47]. | Yes, gradually as apps launch; files are recreated by the prefetcher [47]. | Yes (`%WINDIR%\Prefetch`) | **No OS cleanup handler or cmdlet exists** (not in Disk Cleanup/Storage Sense). If the product insists, only an elevated narrow file deletion of top-level `%WINDIR%\Prefetch\*.pf` (e.g. `Remove-Item -LiteralPath ...\*.pf -File`, no `-Recurse`) using documented PowerShell `Remove-Item` [46]. Mark `[U]` for modern builds/VM testing. | Only top-level `*.pf`; never recurse, never touch subdirectories such as `ReadyBoot`, never delete other files. This is the only Advanced item without an official Microsoft cleanup mechanism; keep it off by default and clearly warn of temporary launch slowdown [47]. |
| **Recycle Bin (Shell API only)** | Permanently deletes items already in the Recycle Bin; cannot be undone. Preview via `SHQueryRecycleBinW` gives only count and size, not a file list [11]. | No — it is a holding area, not recreated. | No for the current user's bin (Shell API requires no elevation; inaccessible drives are skipped) [11][12]. | Shell API: `SHQueryRecycleBinW` for totals [11]; `SHEmptyRecycleBinW` to empty (use flags only after our own explicit confirmation) [12]. `pszRootPath=NULL`/empty targets all drives; prefer per-drive calls with per-bin preview/confirmation [11][12]. | Never traverse `$Recycle.Bin`: BleachBit followed a reparse point and deleted ~700 GB of `D:` [23]. Use Shell API only; no raw path deletion. |
| **Memory dumps** | Crash dumps are copies of process/kernel memory and can contain documents, passwords, tokens, and other sensitive data; they are also diagnostic evidence for a crash. No ordinary user files are deleted, but the copy may be the only remaining evidence [9][48][55]. | Only new crashes create new dumps. | System dumps: Yes (handlers). User `CrashDumps`: No. | Disk Cleanup handlers **"System error memory dump files"** (`%WINDIR%\*.dmp`, includes `Memory.dmp`) and **"System error minidump files"** (`%WINDIR%\Minidump\*.dmp`), elevated [4][48][55]; cleanup recommendations/Disk Cleanup [5]. User LocalDumps default folder `%LOCALAPPDATA%\CrashDumps` has no documented cleanup handler [9][10]. | Never delete arbitrary `.dmp` files by hand. System dumps: handler only. For user LocalDumps: if offered, only top-level `*.dmp` in `%LOCALAPPDATA%\CrashDumps`, no recursion, skip if per-app `DumpFolder` overrides exist/are unknown [9][10]; preview warns the dump may hold secrets. |
| **WER reports** | Windows Error Reporting queued/archived reports and report temp data; can contain diagnostic logs, memory snippets, paths/usernames, and support evidence. | Yes, new crashes/errors create new reports. | Yes (handler for `%PROGRAMDATA%` WER) [10][14]. | Disk Cleanup cleanup handler **"Windows Error Reporting Files"** via Storage Sense/Cleanup recommendations/Disk Cleanup [4][5][10]. WER archive/queue defaults are documented (archive 1000 files, queue 50) [10]. | Never delete `ReportQueue` by hand: it holds reports not yet sent [10][14]. Prefer the handler; Winapp2 lists only `ReportArchive` and `Temp` [14]; Q&A covers `ReportArchive` only [37], `Temp` is Winapp2-only `[W]`. Direct `ReportArchive`/`Temp` deletion (if implemented) needs VM check; never `ReportQueue`. |
| **Windows Temp** | Temp files in `%WINDIR%\Temp` (installer/log remnants, in-use files skipped); only files older than 7 days. `%WINDIR%\SystemTemp` and other system temp roots are **not** included. | Yes, apps/services recreate temp files as needed. | Yes. | Disk Cleanup **"Temporary Files"** cleanup handler via Storage Sense/Cleanup recommendations/Disk Cleanup [1][4][6]; `cleanmgr` docs say temp files unmodified for over a week are safe to delete [1]. Local handler config covers user Temp, Windows Temp, logs, and SystemTemp [L] — so the handler is broader than this row. | Do not use the handler blindly for a "Windows Temp only" confirmation: it also targets user Temp/logs/SystemTemp. Instead direct-allowlist only `%WINDIR%\Temp` files with the 7-day per-file rule; never `SystemTemp` (inaccessible to non-SYSTEM [3]), never `Windows\Logs` or `System32\LogFiles`. If invoking the handler, disclose all handler locations. Path is Winapp2/observed `[W]`/`[L]`, VM check. |

## 3. Never touch (not offered at any tier)

| Target | Reason |
|--------|--------|
| Registry cleaning | Microsoft does not support it; risk of removing needed entries exceeds any benefit [29]. |
| Raw `%WINDIR%\WinSxS` or `%WINDIR%\Installer` deletion | WinSxS deletion can prevent booting/updating; only DISM/cleanup handling is allowed [8]. Installer is the MSI/patch repair cache and breaking it breaks servicing `[I]`. |
| System Restore / Volume Shadow Copies / `System Volume Information` | Deleting shadows destroys rollback/backup history and is not recoverable `[I]`. |
| Event logs (`%WINDIR%\System32\winevt\Logs`) and `.etl` traces | Security/audit/forensic evidence; small space; never `[I]`. |
| Personal folders: Downloads, Desktop, Documents, Pictures, Videos, OneDrive | User files. Windows 10 1809 added a Downloads Disk Cleanup entry (unchecked by default) and users lost files when selecting all [28]. Storage Sense Downloads cleanup is opt-in with a day threshold; not our default [6][50]. |
| `%WINDIR%\System32`, `SysWOW64`, `WinNT`, boot/EFI/Recovery | OS binaries/boot chain; deletion can make Windows unbootable `[I]`. |
| `SoftwareDistribution\DataStore`, entire `SoftwareDistribution`, `catroot2` | Servicing database; only Microsoft's troubleshooting reset stops services and touches these [13]. Advanced Windows Update cleanup uses handler/DISM only. |
| Browser profile data (cookies, history, passwords, bookmarks, sessions, SQLite sidecars) | User data; CCleaner wiped Firefox extension settings via `.sqlite-shm`/`.sqlite-wal` [26]. |
| `pagefile.sys`, `swapfile.sys`, `hiberfil.sys` | System-managed virtual memory/hibernation; disabling page file can freeze/crash at commit limit and breaks dumps [35]. |
| Windows Defender quarantine/antivirus state | Security recovery data; deleting weakens protection `[I]`. |
| Program Files / ProgramData unknown caches | No documented owner or recreate guarantee; allowlist only known app cache subdirectories `[I]`. |
| `%WINDIR%\SystemTemp` and other system temp/log roots | `SystemTemp` is inaccessible to non-SYSTEM processes [3]; logs/System32 log files have no user-safe owner. Do not include. |
| User temp via env overrides or profile/Windows/drive root | F1: env can point elsewhere (`TMP=D:\work`, unset vars) [3]; fail closed with default known-folder root only. |
| Teams (classic/new) | Classic EOL 2025-07-01 [53]; new Teams paths unverified `[U]`. |
| Gradle whole cache, NuGet global packages in v1 | Gradle manages caches itself [22]; NuGet global packages need `.nupkg.metadata` ordering and restore [21]; no default deletion. |

## 4. Optimizations that are useful and fully reversible

| Optimization | Change | Save to undo | Restore | Verdict |
|--------------|--------|--------------|---------|---------|
| Disable startup apps | For `HKCU`/`HKLM\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run` (also `Run32`, `StartupFolder`), write a disabled marker; never delete the app's `Run` entry. First DWORD `02`/`06` = enabled; others disabled; exact 12-byte timestamp layout is `[U]` [31][32]. | Exact existing `REG_BINARY` per value name, or record "absent". | Write back exact saved blob; if absent, delete value. Verify timestamp semantics on a VM. | Useful/low risk; skip security/input/GPU drivers. |
| Change active power plan | `powercfg /setactive <scheme_GUID>`; read with `powercfg /getactivescheme` or `PowerGetActiveScheme`. | Previous active scheme GUID. Never edit/delete schemes. | `powercfg /setactive <previous_GUID>` [30]. | Useful; never force high performance on battery without opt-in. |
| Visual effects / animations | Preset "Adjust for best performance" / transparency off. | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects\VisualFXSetting` DWORD, `HKCU\Control Panel\Desktop\UserPreferencesMask` binary, and (if toggled) `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize\EnableTransparency`; record absence. | Restore exact values/delete absent values; sign out/restart. Microsoft does not document the full write set of the Performance Options UI; ship only after VM diff `[U]` [33]. | Useful on low-end/remote; defer until VM test. |

Do **not** do service/startup-task disabling, scheduled-task editing, driver updates, network/TCP
"tweaks", Defender/Windows Update disabling, telemetry blockers, or registry cleaning; they add
security/servicing risk or lack exact reversible state [29].

### Snake oil we reject

- **Registry cleaning**: Microsoft policy: risk > benefit [29]. The KB2563254 link now redirects
  to the support home from this environment; policy quoted via Microsoft Q&A [29].
- **RAM cleaners / working-set boosters**: `EmptyWorkingSet`/`SetProcessWorkingSetSizeEx` only
  remove resident pages [34]; forcing re-faults pages and does not produce durable speedup `[I]`.
- **Disabling the page file**: Microsoft documents it extends commit limit and backs crash
  dumps; hitting commit limit causes freezing/crashing [35]. No modern speed gain `[I]`.
- **Manual WinSxS deletion**: Microsoft warns it can prevent booting/updating [8].
- **Prefetch cleaners**: Microsoft's prefetcher recreates `.pf` files; periodic clearing is
  unnecessary and temporarily slows launches [47]. We expose it only as an Advanced opt-in with
  explicit warning, not as a default "booster".

## 5. Real incidents and lessons

Rows 1–5 are data loss/deletion incidents; row 6 is a supply-chain compromise shaping our
no-network/no-updater rule. Row 3 is a user report that was not reproduced.

| Incident | Cause | Lesson for ezcleaner | Src |
|----------|-------|----------------------|-----|
| BleachBit "Empty recycle bin" erased ~700 GB of a fixed NTFS `D:` partition (2017) | Cleaner followed a reparse point/junction inside `$Recycle.Bin` and deleted the link target; user killed it after 700 GB | Never traverse reparse points; delete links only; use Shell API and preview | [23] |
| BleachBit 4.6.0 deleted Desktop files/folders without showing them in preview (2024) | Root cause unclear; maintainer fixed in 5.0.2-dev and added safety tests | No traversal from profile roots; test preview == deletion; fail closed | [24] |
| User reported BleachBit 4.4.2 wiped Chrome plugins/extensions/bookmarks | User report, not reproduced `[U]`; user says standard options; maintainer says standard options should not do this | Never delete profile roots/wildcard `*Cache*`; allowlist cache dirs; never `Web Data`/`Login Data` | [25] |
| CCleaner wiped Firefox extension settings (Firefox 79+, 2020) | CCleaner matched `*.sqlite-shm`/`*.sqlite-wal` as cache; they are live SQLite WAL/sync data | Extension rules unsafe; directory+type allowlist; SQLite sidecars are data | [26] |
| Windows 10 1809 Disk Cleanup added a Downloads entry; users who selected all lost Downloads | Entry was unchecked by default, but users selecting defaults/all lost files | Never include personal folders; no "select all"; show exact paths, default off | [28] |
| CCleaner 2017 build-server compromise (5.33.6162) | Attackers modified build to ship a backdoor; ~2.27M affected | Stay offline; no auto-updater/network; minimal reproducible supply chain | [27] |

## 6. Recommended v1 scope

- **Default v1 (after VM checks for every `[W]`/`[S]` path):** user Temp (known-folder root,
  `GetTempPath2W` match, fail closed, 7-day per-file rule); browser caches (Chrome, Edge, Brave,
  Firefox; exact cache dirs only); app caches (Discord, Slack, VS Code `GPUCache`); thumbnail
  cache (`thumbcache_*.db` + `IconCache.db` after VM; or the Disk Cleanup `Thumbnails` handler);
  shader caches (exact v1 list in row notes, after VM).
- **Developer caches: off by default.** Only HTTP caches (`npm\...\_cacache`, NuGet `v3-cache`)
  are age-0 candidates, still off by default and skipped on any override. pip/Cargo are opt-in
  off by default with offline/removed-upstream warnings. NuGet global packages and Gradle are
  excluded from v1 (`ask` only); Gradle must never be a default/age-0 deletion.
- **Advanced tier: never preselected, one confirmation each** — Windows.old, Windows Update
  leftovers, Delivery Optimization, Prefetch (`*.pf` only), Recycle Bin (Shell API only), memory
  dumps, WER, Windows Temp, each exactly as specified in section 2. Admin items appear only if
  already elevated; no UAC prompt.
- **Never offered:** registry cleaning; raw WinSxS or Installer deletion; restore points/VSS;
  event logs/ETL; personal folders including Downloads; browser profile data; `SystemTemp`;
  user Temp via env overrides/wrong roots; Teams (classic EOL, new unverified).
- **Regression candidates for the engine on `MemFs`:** F1/F2/F7/F13 rules (temp root mismatch,
  tool overrides, npm `_cacache` only, per-file age uses newest of creation/modification).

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
43. Microsoft Support, "Delete your previous version of Windows" — https://support.microsoft.com/en-us/windows/deployment/install-upgrade/delete-your-previous-version-of-windows
44. Microsoft Support KB5012334, "Delete the Windows.old folder using Storage sense" — https://support.microsoft.com/en-us/topic/kb5012334-delete-the-windows-old-folder-using-storage-sense-in-the-settings-app-e12f9d84-ad7f-4780-9406-465670157f8e
45. Microsoft Learn, `Delete-DeliveryOptimizationCache` — https://learn.microsoft.com/en-us/powershell/module/deliveryoptimization/delete-deliveryoptimizationcache
46. Microsoft Learn, `Remove-Item` — https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/remove-item
47. Microsoft Learn archive, "Misinformation and The Prefetch Flag" — https://learn.microsoft.com/en-us/archive/blogs/ryanmy/misinformation-and-the-the-prefetch-flag
48. Microsoft Learn, "Read small memory dump files" — https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/read-small-memory-dump-file
49. Microsoft Support, "Free up space for Windows updates" — https://support.microsoft.com/en-us/windows/deployment/updates-lifecycle/free-up-space-for-windows-updates
50. Microsoft Support, "Manage drive space with Storage Sense" — https://support.microsoft.com/en-us/windows/experience/storage-filemanagement/manage-drive-space-with-storage-sense
51. npm Docs, `npm cache` (`_cacache`, default path) — https://docs.npmjs.com/cli/v11/commands/npm-cache
52. npm Docs, `npx` — https://docs.npmjs.com/cli/v11/commands/npx
53. Microsoft Learn, "End of availability for classic Teams client" — https://learn.microsoft.com/en-us/microsoftteams/teams-classic-client-end-of-availability
54. MDN, `CacheStorage` — https://developer.mozilla.org/en-US/docs/Web/API/CacheStorage
55. Microsoft Learn, "Configure system failure and recovery options" — https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/configure-system-failure-and-recovery-options

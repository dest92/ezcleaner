# Review 0002: cleaner research (`docs/research/cleaners.md`)

Verdict: FAIL
Reviewed-Commit: 74bc2d71b37f95fc44fa420b716250f29adeb004

Independent review, 2026-12-26. Line numbers (L) refer to `docs/research/cleaners.md` at the
reviewed commit. `[I]` marks reviewer inference. The document must not drive a deletion
allowlist until the Critical and High findings are fixed.

## Sources used below

- W2: https://github.com/MoscaDotTo/Winapp2/blob/master/Winapp2.ini (version 261121)
- GTP: https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-gettemppath2w
- WER: https://learn.microsoft.com/en-us/windows/win32/wer/wer-settings
- MDN: https://developer.mozilla.org/en-US/docs/Web/API/CacheStorage
- NPM: https://docs.npmjs.com/cli/v11/commands/npm-cache and https://docs.npmjs.com/cli/v11/commands/npx
- GRADLE: https://docs.gradle.org/current/userguide/directory_layout.html
- TEAMS: https://learn.microsoft.com/en-us/microsoftteams/teams-classic-client-end-of-availability

## Findings

| ID | Severity | Line | Finding and required change | Evidence |
|----|----------|------|------------------------------|----------|
| F1 | Critical | 38, 158 | The temp root is taken from the environment and never validated. For non-SYSTEM processes `GetTempPath2W` returns `TMP`, then `TEMP`, then `USERPROFILE`, then the Windows directory, does not check the path and keeps symlinks. With `TMP=D:\work`, or both unset, a recursive 7-day clean deletes user files or the profile. L158 also says `%TEMP%`, which disagrees with L38 when `TMP` differs. Require: default `LocalAppData` known folder + `Temp`; if the API result differs, skip; reject a drive root, profile root, Windows directory, or a reparse point in the root or any ancestor. | GTP |
| F2 | High | 58-63, 162 | Tool overrides (`NPM_CONFIG_CACHE`, `CARGO_HOME`, `GRADLE_USER_HOME`, `NUGET_HTTP_CACHE_PATH`, `npm config get cache`, `pip cache dir`) are offered as deletion roots. Any of them can point at a project or data folder. Require: default location only and skip when overridden, or a specified ownership check that fails closed. `[I]` | https://docs.npmjs.com/cli/v11/configuring-npm/folders |
| F3 | High | 57, 164 | v1 lists VS Code `Cache`, `Code Cache` and `GPUCache` citing [14]. W2 lists only `%APPDATA%\Code\GPUCache` (plus `Local Storage`, which is app data), and L57 itself marks the other two `[U]`. Remove them from v1 or verify them. | W2, `[Microsoft VS Code *]` |
| F4 | High | 40, 168 | `iconcache_*.db` has no supporting source. `thumbcache_*.db` is cited to [14], which has no such rule; only Wikipedia [38] names it. [5] names the Thumbnails category, not paths. W2 supports only `IconCache.db`. | W2, `[Windows Shell *]`; https://en.wikipedia.org/wiki/Windows_thumbnail_cache |
| F5 | High | 50, 172 | WER `ReportQueue` is unsupported. W2 lists `ReportArchive` and `Temp` only, the Q&A [37] covers `ReportArchive` only, and [10] gives no `ProgramData` path. The queue holds reports not yet sent. Drop `ReportQueue`. | W2, `[Windows Error Reporting *]`; WER |
| F6 | High | 55, 70-71 | Confirmed conflict: Slack `Service Worker\CacheStorage` is "safe", while the notes call Winapp2 `Service Worker` rules a warning. Cache Storage is written by app scripts and can back offline use; it is not the HTTP cache. Only W2 lists it. Remove it from row 18. v1 item 4 omits it, so keep it omitted. | MDN; W2, `[Slack *]` |
| F7 | High | 58, 162 | The whole `%LOCALAPPDATA%\npm-cache` is not a cache only. npm's cache is its `_cacache` subfolder; `npx` installs runnable packages in the same root (`_npx`), which may be running `[I]`. Allow `_cacache` only. | NPM |
| F8 | High | 39, 170 | v1 cleans `%WINDIR%\SystemTemp` from an elevated process, but Microsoft says it is inaccessible to non-SYSTEM processes, and v1 does not run as SYSTEM. Drop it, or prove access in a VM without taking ownership or changing ACLs. | GTP, Remarks |
| F9 | Medium | 63, 162 | Gradle `caches` as a whole with age 0 is not "safe". Gradle keeps resources 7 or 30 days, and its page does not say that deleting the whole folder by hand is safe. Dependencies may no longer be downloadable and a daemon holds locks. Make it `ask`, or narrow it and apply an age. | GRADLE |
| F10 | Medium | 58-63, 156 | "All are safe and non-destructive" is too strong for developer caches: offline builds fail, removed upstream or private dependencies cannot be fetched again, and pip's locally built wheels need their toolchain. Age 0 is defensible only for HTTP caches (`_cacache`, `v3-cache`). Ship the rest opt-in and off by default. | https://pip.pypa.io/en/stable/topics/caching/ ; https://doc.rust-lang.org/cargo/guide/cargo-home.html |
| F11 | Medium | 56, 164 | Classic Teams has not worked since 2025-07-01, so v1 targets a dead client, with Winapp2 wildcard support only, inside a tree that also holds cookies and IndexedDB. Remove it from v1. | TEAMS; W2, `[Microsoft Teams *]` |
| F12 | Medium | 45-48, 160 | `Cache\Cache_Data`, `Code Cache` and `GPUCache` are not named by any vendor source cited. [15] gives the user data root only, and [14] matches them through `*Cache*`, which L70-71 rejects. Label them Winapp2-only and VM-verify them; specify how profiles are enumerated. | https://chromium.googlesource.com/chromium/src/+/main/docs/user_data_dir.md |
| F13 | Medium | 38, 158 | The 7-day rule does not say what a directory's age is, and extracted or copied files can keep old modification times. Apply it per file using the newest of creation and modification, then remove only empty directories. [1] supports 7 days; [1][3] do not support "highest space recovered for almost zero risk". `[I]` | https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cleanmgr |
| F14 | Medium | 38 | Missing claim: `GetTempPath2W` needs Windows 11 build 22000, or Windows 10 1607+ only with the March 2025 updates. The scope includes Windows 10, so specify dynamic lookup and a fail-closed fallback. | GTP, Requirements |
| F15 | Medium | 41-44, 166 | Every shader path rests on Winapp2 alone, several through wildcards (`NVIDIA\*Cache`, `AMD\*Cache`). The NVIDIA page [17] returned HTTP 403, so it is unverified here. v1 says "per-user", but row 44 includes `ProgramData`; state the exact v1 list. | W2; https://nvidia.custhelp.com/app/answers/detail/a_id/5735 |
| F16 | Low | 49, 172 | "No user data" is wrong for dumps: they are copies of process memory and may hold documents or credentials, and may be a developer's only evidence. Say so in the preview. `[I]` | https://learn.microsoft.com/en-us/windows/win32/wer/collecting-user-mode-dumps |
| F17 | Low | 59 | pip on Windows: [19] documents `XDG_CACHE_HOME` for Linux and macOS, not for Windows. | https://pip.pypa.io/en/stable/topics/caching/ |
| F18 | Low | 150 | "Microsoft later heard the feedback" is not in [28]. | https://www.bleepingcomputer.com/news/microsoft/psa-disk-cleanup-cleans-downloads-folder-in-windows-10-october-2018-update/ |

## Section 4 incidents

| Source | Result |
|--------|--------|
| [23] | Confirmed: one user report of about 700 GB; the maintainer then changed BleachBit not to follow links in the Recycle Bin |
| [24] | Confirmed, including root cause unclear and the 5.0.2 dev-build fix |
| [25] | Confirmed as an unreproduced report; it does not show that wildcards caused it |
| [26] | Confirmed |
| [27] | Confirmed |
| [28] | Partly: the Downloads entry, unchecked by default, is confirmed; see F18 |

## v1 paths

"Confirmed" means a vendor or other non-Winapp2 source names the location. It does not override
a finding on the same row.

| v1 path | Result |
|---------|--------|
| User temp, default `%LOCALAPPDATA%\Temp`, age 7d | Confirmed age; **reject** the resolution rule (F1) |
| Chrome, Edge, Brave `Cache\Cache_Data`, `Code Cache`, `GPUCache` | Only Winapp2 (wildcard) |
| Firefox `cache2` | Confirmed (ForensicArtifacts, not Mozilla) |
| npm `npm-cache` | **Reject** the root; `_cacache` confirmed |
| pip `%LOCALAPPDATA%\pip\Cache` | Confirmed |
| Cargo `registry\cache`, `registry\src`, `git\db` | Confirmed; opt-in (F10) |
| NuGet `v3-cache` | Confirmed |
| Gradle `caches` | **Reject** as safe at age 0 (F9) |
| Tool environment overrides | **Reject** (F2) |
| Discord `Cache`, `Code Cache`, `GPUCache` | Only Winapp2 (wildcard) |
| Slack `Cache`, `Code Cache`, `GPUCache` | Only Winapp2 (wildcard) |
| Slack `Service Worker\CacheStorage` (row 18, not v1) | **Reject** |
| Classic Teams caches | **Reject** (F11) |
| VS Code `GPUCache` | Only Winapp2 |
| VS Code `Cache`, `Code Cache` | **Reject**, unsupported |
| `D3DSCache` | Only Winapp2 |
| NVIDIA `DXCache`, `GLCache`, `ComputeCache`, `NV_Cache` | Only Winapp2 |
| AMD `DxCache`, `GLCache`, `VkCache`; Intel `ShaderCache` | Only Winapp2 |
| `thumbcache_*.db` | Confirmed by Wikipedia only |
| `iconcache_*.db` | **Reject**, unsupported |
| `IconCache.db` | Only Winapp2 |
| `%WINDIR%\Temp` | Only Winapp2 for the path |
| `%WINDIR%\SystemTemp` | **Reject** for a non-SYSTEM process (F8) |
| `%LOCALAPPDATA%\CrashDumps` | Confirmed |
| WER `ReportArchive` | Only Winapp2 and a Q&A answer |
| WER `Temp` | Only Winapp2 |
| WER `ReportQueue` | **Reject**, unsupported |

## Commands and environment

- `git show --stat 74bc2d71b37f95fc44fa420b716250f29adeb004`: one file added. Exit 0.
- `just check-all` at that commit: exit 0 (check ok, 0 lint findings, 3 Blood tests and 11
  Python tests passed).
- Sources fetched with `curl` into the session scratchpad. [17] returned 403 (also through a
  second fetch tool). Sources 4-8 outside v1 and section 4 were only partly read, and 11-13,
  29-35 and 39-42 were not opened.
- Windows 11 Pro 10.0.26100, Blood 0.0.23.

## Folder presence on this machine

Existence checks by name only; no contents were opened and nothing was changed.

- Present: user `Temp`, `D3DSCache`, NVIDIA `DXCache`, `GLCache`, `ComputeCache`, AMD `DxCache`,
  `VkCache`, Chrome, Edge and Brave `Cache\Cache_Data`, `npm-cache` with `_cacache` and `_npx`,
  pip cache, Cargo `registry\cache` and `registry\src`, Discord `Cache`, VS Code `Cache`,
  `Code Cache`, `GPUCache`, `CachedData`, `thumbcache_*.db`, `iconcache_*.db`, `IconCache.db`,
  `CrashDumps`, Windows `Temp`, `SystemTemp`, WER `ReportArchive`, `ReportQueue`, `Temp`.
- Absent: `NV_Cache`, AMD `GLCache`, Intel `ShaderCache` (LocalLow), Firefox profiles, Cargo
  `git\db`, NuGet `v3-cache`, Gradle `caches`, Slack, classic Teams, new Teams.

Presence shows that a name exists, not that deleting it is safe.

## Regressions and pending evidence

No deletion code exists yet, so no eval can fail or pass. The deletion-policy spec should turn
F1, F2, F7 and F13 into `regressions/` evals on `MemFs` when the engine lands. Pending: VM
checks for F8, F12 and F15.

# Curated reversible tweaks

Research for ezcleaner, 2026-12-26 (revised after review 0009). Source data:
ChrisTitusTech/winutil, MIT, commit `aae45786e58737aa1eb8d6694d20100178a07895`,
`config/tweaks.json` (69 entries) [W], parsed as data only. No winutil script, registry write or
tweak code was executed.

**Shipping decision:** v1 ships exactly **A1, A2, A3 and A10**. A5, A7, A8 need a VM proof and
are candidates; A11 and A12 are candidates, not v1. A4, A6 and A9 are dropped. No higher-level
elevation is needed for v1; the app's unelevated process owns the undo record.

Evidence tags: **[O]** official Microsoft/vendor documentation; **[S]** secondary; **[W]**
Winapp2-only; **[U]** needs disposable-VM verification; **[I]** inference; **[L]** read-only
local registry observation (no URL). All external facts have a source at the bottom.

## 1. Classification of all 69 winutil entries

Classes: **v1** = shipped final proposal; **candidate** = deferred pending VM proof/not in v1;
**advanced** = compliant but not selected; **reject** = dropped or violates a rule.

| # | winutil ID | Content | Class | Reason |
|---|------------|---------|-------|--------|
| 01 | `WPFTweaksActivity` | Activity History - Disable | advanced | HKLM policy DWords, admin/privacy-only; fixed remove-entry undo unsafe. |
| 02 | `WPFTweaksHiber` | Hibernation - Disable | reject | `powercfg` script and power behaviour change. |
| 03 | `WPFTweaksWidget` | Widgets - Remove | reject | Removes Appx packages via script/process kill. |
| 04 | `WPFTweaksRevertStartMenu` | Start Menu Previous Layout | reject | Undocumented FeatureManagement override; version-fragile. |
| 05 | `WPFTweaksDisableStoreSearch` | Store Search Results - Disable | reject | Store permission/files script. |
| 06 | `WPFTweaksLocation` | Location Tracking - Disable | reject | Disables `lfsvc` service plus HKLM. |
| 07 | `WPFTweaksServices` | Services - Set to Manual | reject | Bulk service startup changes. |
| 08 | `WPFTweaksSvcHostSplitting` | svchost Splitting - Disable | reject | Script/hardware-dependent tuning. |
| 09 | `WPFTweaksBraveDebloat` | Brave Browser - Debloat | reject | HKLM browser policies; disables security reporting. |
| 10 | `WPFTweaksDisableWarningForUnsignedRdp` | RDP Unsigned Warnings - Disable | reject | Disables a security warning. |
| 11 | `WPFTweaksEdgeDebloat` | Microsoft Edge - Debloat | reject | HKLM Edge policy/extension block/security reporting. |
| 12 | `WPFTweaksConsumerFeatures` | ConsumerFeatures - Disable | advanced | HKLM policy, admin; not selected/VM. |
| 13 | `WPFTweaksTelemetry` | Telemetry - Disable | reject | Services/script/Defender changes; bulk. |
| 14 | `WPFTweaksDeliveryOptimization` | Delivery Optimization - Disable | candidate A12 | Documented policy DWORD, but edition/default wording unresolved; not v1. |
| 15 | `WPFTweaksRemoveEdge` | Microsoft Edge - Remove | reject | Uninstalls Edge via script/winget restore. |
| 16 | `WPFTweaksDisableBitLocker` | BitLocker - Disable | reject | Script disables disk encryption. |
| 17 | `WPFTweaksUTC` | Date & Time - Set to UTC | advanced | HKLM QWord; niche dual-boot admin tweak. |
| 18 | `WPFTweaksRemoveOneDrive` | OneDrive - Remove | reject | Script uninstall/ACL and winget restore. |
| 19 | `WPFTweaksRemoveHomeAndGallery` | Explorer Home and Gallery | advanced | Shell CLSID hacks; needs VM. |
| 20 | `WPFTweaksDisplay` | Visual Effects - Best Performance | reject | Script binary mask; undocumented values/fixed undo. |
| 21 | `WPFTweaksReservedStorage` | Disable Reserved Storage | reject | DISM command; update prerequisite. |
| 22 | `WPFTweaksRestorePoint` | Restore Point - Create | reject | Script action, not a reversible preference. |
| 23 | `WPFTweaksEndTaskOnTaskbar` | End Task With Right Click | candidate A5 | Value from Microsoft script; 0/build/apply unverified; VM proof needed. |
| 24 | `WPFTweaksStorage` | Storage Sense - Disable | reject | Removes OS cleanup benefit. |
| 25 | `WPFTweaksWindowsAI` | Windows AI - Disable/Remove | reject | Appx removal and policy script. |
| 26 | `WPFTweaksWPBT` | WPBT - Disable | advanced | HKLM DWord; firmware/vendor policy risk. |
| 27 | `WPFTweaksPreventDeviceMetadataFromNetwork` | Device Companion Apps - Prevent | advanced | HKLM policy, admin; not selected/VM. |
| 28 | `WPFTweaksRazerBlock` | Razer Auto-Install - Disable | reject | ACL/driver-search/co-installer script. |
| 29 | `WPFTweaksLogiBlock` | Logitech Auto-Install - Disable | reject | Process kill/ACL script. |
| 30 | `WPFTweaksDisableNotifications` | Notifications & Calendar - Disable | advanced | HKCU DWords but disables all notifications. |
| 31 | `WPFTweaksBlockAdobeNet` | Adobe URL Block List | reject | Downloads list and edits hosts file. |
| 32 | `WPFTweaksRightClickMenu` | Right-Click Menu Previous Layout | reject | Custom script. |
| 33 | `WPFTweaksDiskCleanup` | Disk Cleanup - Run | reject | `cleanmgr` and DISM `/ResetBase`; irreversible update loss. |
| 34 | `WPFTweaksDeleteTempFiles` | Temporary Files - Remove | reject | Cleanup script; separate cleaner track. |
| 35 | `WPFTweaksIPv46` | IPv4 Preferred | reject | TCP/IP stack change. |
| 36 | `WPFTweaksTeredo` | Teredo - Disable | reject | Network change plus `netsh` script. |
| 37 | `WPFTweaksDisableSearchIndexing` | Windows Search Indexing - Disable | reject | Disables WSearch service plus script. |
| 38 | `WPFTweaksDisableIPv6` | IPv6 - Disable | reject | Network command plus TCP/IP registry. |
| 39 | `WPFTweaksDisableBGapps` | Background Apps - Disable | advanced | HKCU DWord; may break sync/notifications. |
| 40 | `WPFTweaksDisableExplorerAutoDiscovery` | Explorer Auto Folder Discovery | reject | Script edits Bags/BagMRU shell state. |
| 41 | `WPFToggleDetailedBSoD` | BSoD Verbose Mode | advanced | HKLM DWords; crash-only. |
| 42 | `WPFToggleBatteryPercentage` | System Tray Battery Percentage | reject | **Dropped:** registry value name unsupported by Microsoft sources; docs describe Settings only. |
| 43 | `WPFToggleDarkMode` | Dark Theme for Windows | **v1 A3** | Documented colour values; no setter; guarded write + notification. |
| 44 | `WPFToggleShowExt` | File Explorer File Extensions | **v1 A1** | Use `SHGetSetSettings` (`SSF_SHOWEXTENSIONS`); security awareness benefit. |
| 45 | `WPFToggleHiddenFiles` | File Explorer Hidden Files | **v1 A2** | Use `SHGetSetSettings` (`SSF_SHOWALLOBJECTS`); troubleshooting benefit. |
| 46 | `WPFToggleVerboseLogon` | Logon Verbose Mode | advanced | HKLM policy DWord; diagnostic only. |
| 47 | `WPFToggleNewOutlook` | New Outlook Version | reject | Office-specific policies; not universal. |
| 48 | `WPFToggleScrollbars` | Scrollbars Always Visible | reject | **Dropped:** registry value name unsupported by Microsoft sources; settings-only docs. |
| 49 | `WPFMultiplaneOverlay` | Multiplane Overlay | reject | GPU/driver compatibility; no closed values in JSON. |
| 50 | `WPFToggleMouseAcceleration` | Mouse Acceleration | **v1 A10** | Documented mouse API; Use `SPI_GETMOUSE`/`SPI_SETMOUSE`, not raw strings. |
| 51 | `WPFToggleNumLock` | Num Lock on Startup | advanced | Needs `.DEFAULT` hive plus HKCU; partial effect. |
| 52 | `WPFToggleWindowSnapping` | Window Snapping | advanced | Legacy HKCU value; modern Snap Layouts effect unverified. |
| 53 | `WPFToggleStandbyFix` | S0 Sleep Network Connectivity | advanced | Undocumented power GUID; battery/network side effects. |
| 54 | `WPFToggleS3Sleep` | S3 Sleep | reject | HKLM ACPI/Modern Standby override; hardware risk. |
| 55 | `WPFToggleHideSettingsHome` | Settings Home Page | advanced | HKCU policy string; low benefit/ambiguous value. |
| 56 | `WPFToggleBingSearch` | Start Menu Bing Search | advanced | HKCU DWord; newer search policy may ignore it. |
| 57 | `WPFToggleLoginBlur` | Logon Screen Acrylic Blur | advanced | HKLM policy DWord; cosmetic. |
| 58 | `WPFToggleDisableLockscreen` | Lock Screen - Disable | reject | Removes lock-screen privacy layer via HKLM. |
| 59 | `WPFToggleStartMenuRecommendations` | Start Menu Recommendations | reject | HKLM PolicyManager/Explorer policies with Spotlight side effect. |
| 60 | `WPFToggleStickyKeys` | Sticky Keys | reject | Accessibility feature; changing Flags can break assistive use. |
| 61 | `WPFToggleTaskbarAlignment` | Taskbar Centered Icons | candidate A7 | Winutil DWORD name/value inferred; [7] differs; VM proof needed. |
| 62 | `WPFToggleTaskbarSearch` | Taskbar Search Icon | advanced | HKCU DWord; enum/build differences. |
| 63 | `WPFToggleTaskView` | Taskbar Task View Icon | candidate A8 | Winutil DWORD inferred; [7] differs; VM proof needed. |
| 64 | `WPFToggleGameMode` | Game Mode | reject | **Dropped:** normally already on; default/version unverified; no noticeable benefit. |
| 65 | `WPFToggleLongPaths` | Enable Long Paths | candidate A11 | Documented HKLM DWord, admin/reboot; not v1. |
| 66 | `WPFOOSUbutton` | O&O ShutUp10++ - Run | reject | Downloads/executes third-party exe. |
| 67 | `WPFchangedns` | DNS - Set to | reject | Network/DNS adapter change; no closed values. |
| 68 | `WPFAddUltPerf` | Ultimate Performance Profile | reject | Power-plan shell command/admin. |
| 69 | `WPFRemoveUltPerf` | Ultimate Performance Profile - Remove | reject | Power-plan shell command/admin. |

## 2. Proposals

No proposal restarts or kills Explorer. Undo is conditional (section 3). `L`/`R` are the
interactive user's verified LocalAppData/RoamingAppData. Before offering/applying, skip if any
Group Policy controls the setting (for A1/A2 check `NoFolderOptions` [23]; fail closed when
policy state is unknown `[I]`), if the process token user SID differs from the interactive shell
user SID, or if `HKCU` is not that user's hive `[I]`.

| # | Status | Tweak + benefit | Mechanism, values, versions | Apply / guards / admin | Source | VM checks |
|---|--------|-----------------|-----------------------------|------------------------|--------|-----------|
| A1 | **v1** | **Show file name extensions** — prevents disguised extensions. | `SHGetSetSettings` [17][18][19]: read with `SHELLSTATE.fShowExtensions` and `SSF_SHOWEXTENSIONS`, `bSet=FALSE`; set with `bSet=TRUE`. Registry `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\HideFileExt` REG_DWORD (`0` show, `1` hide) is **recorded only** to restore prior/absence. Windows 10/11 (API since XP). | Unelevated, interactive user; skip policy/user mismatch. **Never restart Explorer**; new windows/next sign-out; live refresh unverified `[U]`. No admin. | [2][4][17][18][19] | Fresh/opposite/absent registry prior; `SHGetSetSettings` round-trip; View state updates in new windows without Explorer restart; absence restored by API restore + delete; API-unavailable fallback skip. |
| A2 | **v1** | **Show hidden items** — reveals hidden files/folders/drives. | `SHGetSetSettings`: `SHELLSTATE.fShowAllObjects` with `SSF_SHOWALLOBJECTS`; leave `fShowSuperHidden` untouched. Registry `...\Explorer\Advanced\Hidden` REG_DWORD (`1` show, `2` hide; `0` not used) **recorded only** for prior/absence. Windows 10/11. | Unelevated, interactive user; skip policy/user mismatch. **Never restart Explorer**; new windows/next sign-out `[U]`. No admin. | [2][4][17][18][19] | Prior absent/1/2; hidden items visible but OS-protected items remain; absence restored via API+delete; no `ShowSuperHidden` change; policy skip. |
| A3 | **v1** | **Dark mode** — reduces eye strain. | No documented setter: write `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize` `AppsUseLightTheme` and `SystemUsesLightTheme` REG_DWORD (`0` dark, `1` light); record both exact values/absence. Windows 10/11. | Unelevated, interactive user. **Skip if contrast theme active** (`SystemParametersInfo(SPI_GETHIGHCONTRAST)`, `HCF_HIGHCONTRASTON` [20][22] `[I]`). After write broadcast `SendMessageTimeout(HWND_BROADCAST, WM_SETTINGCHANGE, 0, L"ImmersiveColorSet", SMTO_ABORTIFHUNG, ...)` [21]; exact lParam is `[I]`/`[U]`. **No Explorer restart**; surfaces may need app relaunch/next sign-out `[U]`. No admin. | [5][6][20][21][22] | Contrast on/off; prior light/dark/mixed/absent; both values verified; notification observed by shell/apps; theme sync/other writers conflict test (T1); no Explorer restart; undo partial write rollback. |
| A10 | **v1** | **Disable mouse acceleration** — precise pointer movement. | Use `SystemParametersInfo(SPI_GETMOUSE, 0, int[3], 0)` [20]: `{MouseThreshold1, MouseThreshold2, MouseSpeed}`; apply off `{0,0,0}` via `SystemParametersInfo(SPI_SETMOUSE, 0, int[3], SPIF_UPDATEINIFILE \| SPIF_SENDCHANGE)` [20]. Defaults documented [`6,10,1`] [10][11][12]. Registry `HKCU\Control Panel\Mouse` REG_SZ `MouseSpeed`/`MouseThreshold1`/`MouseThreshold2` recorded **only** for prior/absence. Windows 10/11 target (docs from Win2000). | Unelevated, interactive user; applies live and broadcasts change via `SPIF_SENDCHANGE`. **No Explorer restart**; no sign-out required `[U]` verify. No admin. | [10][11][12][13][20] | Prior defaults/other/absent; `SPI_GETMOUSE` read-back after set; pointer changes immediately without sign-out; absence restored by `SPI_SETMOUSE` prior then delete strings; API failure report. |

`SHGetSetSettings` is documented as potentially altered or unavailable in later Windows
versions [17]; verify it on the target build and skip if unavailable.

**Candidates (not v1; require VM proof):**

| # | Tweak | Proposed value | Missing evidence / VM proof |
|---|-------|----------------|-----------------------------|
| A5 | End Task on taskbar right-click | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings\TaskbarEndTask` REG_DWORD `1` (Microsoft script [3]; toggle [1]) | `0`/absent semantics, Windows build floor, and live apply are unverified; VM proof required; never restart Explorer. |
| A7 | Taskbar alignment | Winutil DWORD `TaskbarAl` (`0` left, `1` center) under `...\Explorer\Advanced` [W] | [7] does not document this DWORD: it lists a `TaskbarAl` subkey with REG_SZ `SystemSettings_DesktopTaskbar_Al` and 0/1; center default comes from [8]. DWORD name/value/default are **inferred**; VM proof required. |
| A8 | Task View button | Winutil DWORD `ShowTaskViewButton` (`1` show, `0` hide) under `...\Explorer\Advanced` [W] | [7] lists a `ShowTaskViewButton` subkey with REG_SZ `SystemSettings_DesktopTaskbar_TaskView`; toggle is documented [8][9] but DWORD name/default/apply are inferred; VM proof required. |
| A11 | Enable long paths | `HKLM\SYSTEM\CurrentControlSet\Control\FileSystem\LongPathsEnabled` REG_DWORD `1`; Windows 10 1607+/Windows 11; app manifest `longPathAware` also needed; reboot may be needed [14]; admin [W] | Not v1; happy/sad path with longPathAware app, admin boundary, undo exact value/absence. |
| A12 | Delivery Optimization HTTP only | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization\DODownloadMode` REG_DWORD `0` (HTTP only, no peering); values `1` LAN, `2` group, `3` Internet, `99` simple; never `100` [15][16]; admin [W] | Not v1; CSP says default `0` while reference says LAN (`1`); policy table limits editions to Pro/Enterprise/Education/IoT Enterprise; record edition limit and default conflict unresolved `[U]`. |

**Dropped:** A4 Game Mode (normally already on; default/1703+ not in cited source; no noticeable
benefit), A6 battery percentage (winutil value name unsupported; docs describe the Settings
feature only, rollout/build-dependent), A9 scrollbars (winutil value name unsupported; docs
describe the toggle only).

## 3. Undo, records and guards

- **Records:** before any write, save and flush a record in the unelevated per-user journal:
  user SID, setting ID, key/value existence, native type and raw data, API prior state, and
  applied target. Refuse if the record cannot be saved/flushed. Bind every record to the user's
  SID; undo refuses if the current user/SID does not match. The elevated helper is not used for
  v1 and cannot write these records.
- **Conditional undo:** restore only when every live value's type and data still equal the
  applied target (compare value by value). Otherwise refuse, write nothing, and report the
  conflict (user/Settings/another program/theme sync changed it). Restore exact prior type/data,
  or delete values that were absent; verify after each write.
- **Registry only for recording absence:** A1/A2 use `SHGetSetSettings` for apply/undo and read
  `HideFileExt`/`Hidden` only to record prior type/data and absence; after API restore, delete
  values that were absent before and verify. A10 uses `SPI_GETMOUSE`/`SPI_SETMOUSE` for
  apply/undo, recording the Control Panel mouse strings only for absence; after API restore,
  delete those strings if absent before.
- **Partial multi-value writes:** no atomic snapshot is assumed for separate registry/API writes.
  For multi-value changes (A3 two DWORDs; API write followed by registry check), write in a
  deterministic order, verify each step, and on failure roll back already-written values in
  reverse order to the recorded prior/absence. Report partial failure; if rollback fails, report
  unknown/partial state and never auto-retry.
- **No Explorer restart:** never restart or kill Explorer. A1/A2/A3 changes appear in new
  Explorer windows or at the next sign-out; live refresh is `[U]` until VM tested. A10 uses
  `SPIF_SENDCHANGE` (immediate).
- **Guards:** skip on any applicable Group Policy (`NoFolderOptions` for A1/A2 [23]; fail closed
  on unknown policy), skip A3 while a contrast theme is active [20][22], and refuse when the
  process token user SID is not the interactive user's or `HKCU` is the wrong hive `[I]`.
- **winutil `OriginalValue` is fixed, not prior state:** A1 `HideFileExt=1`, A2 `Hidden=0`,
  A3 both `=1`, A10 `0/0/0`; each differs when the user already had the opposite/explicit value
  or absence. A5/A6/A12 use `<RemoveEntry>` and A7/A8/A11 fixed values, which likewise delete or
  overwrite a different prior policy/value. Winutil's 18 `<RemoveEntry>` and 33 fixed-value IDs
  are unsafe as undo for any non-default prior state; the four v1 rows still need the
  actual-prior record above.

## Sources

- [W] winutil source at reviewed commit — https://github.com/ChrisTitusTech/winutil/blob/aae45786e58737aa1eb8d6694d20100178a07895/config/tweaks.json
- [1] Microsoft Learn, "Advanced Windows Settings" — https://learn.microsoft.com/en-us/windows/advanced-settings/
- [2] Microsoft WindowsDeveloperConfig, `registry-explorer.ps1` — https://github.com/microsoft/WindowsDeveloperConfig/blob/main/src/windows-dev-config/steps/registry-explorer.ps1
- [3] Microsoft WindowsDeveloperConfig, `registry-taskbar-search.ps1` — https://github.com/microsoft/WindowsDeveloperConfig/blob/main/src/windows-dev-config/steps/registry-taskbar-search.ps1
- [4] Microsoft Support, "File Explorer in Windows" — https://support.microsoft.com/en-us/windows/experience/fileexplorer/file-explorer-in-windows
- [5] Microsoft Support, "Personalize your Colors in Windows" — https://support.microsoft.com/en-us/windows/experience/personalization/personalize-your-colors-in-windows
- [6] Microsoft Learn, "Reference for Windows 11 and Windows 10 settings" — https://learn.microsoft.com/en-us/windows/apps/develop/settings/settings-common
- [7] Microsoft Learn, "Reference for Windows 11 settings" — https://learn.microsoft.com/en-us/windows/apps/develop/settings/settings-windows-11
- [8] Microsoft Support, "Customize the Taskbar in Windows" — https://support.microsoft.com/en-us/windows/experience/personalization/customize-the-taskbar-in-windows
- [9] Microsoft Support, "Make it easier to focus on tasks" — https://support.microsoft.com/en-us/accessibility/windows/make-it-easier-to-focus-on-tasks
- [10] Microsoft Learn, `MouseSpeed` — https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978664(v=technet.10)
- [11] Microsoft Learn, `MouseThreshold1` — https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978665(v=technet.10)
- [12] Microsoft Learn, `MouseThreshold2` — https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978667(v=technet.10)
- [13] Microsoft Support, "Change mouse settings" — https://support.microsoft.com/en-us/windows/hardware/input-devices/change-mouse-settings
- [14] Microsoft Learn, "Maximum Path Length Limitation" — https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation?tabs=registry
- [15] Microsoft Learn, DeliveryOptimization Policy CSP (`DODownloadMode`) — https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-DeliveryOptimization
- [16] Microsoft Learn, "Delivery Optimization reference" — https://learn.microsoft.com/en-us/windows/deployment/do/waas-delivery-optimization-reference
- [17] Microsoft Learn, `SHGetSetSettings` — https://learn.microsoft.com/en-us/windows/win32/api/shlobj_core/nf-shlobj_core-shgetsetsettings
- [18] Microsoft Learn, `SHELLSTATEW` — https://learn.microsoft.com/en-us/windows/win32/api/shlobj_core/ns-shlobj_core-shellstatew
- [19] Microsoft Learn, SSF Constants — https://learn.microsoft.com/en-us/windows/win32/shell/ssf-constants
- [20] Microsoft Learn, `SystemParametersInfoW` — https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow
- [21] Microsoft Learn, `WM_SETTINGCHANGE` — https://learn.microsoft.com/en-us/windows/win32/winmsg/wm-settingchange
- [22] Microsoft Learn, "High contrast parameter" (`SPI_GETHIGHCONTRAST`) — https://learn.microsoft.com/en-us/windows/win32/winauto/high-contrast-parameter
- [23] Microsoft Learn, ADMX_WindowsExplorer Policy CSP (`NoFolderOptions`) — https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer

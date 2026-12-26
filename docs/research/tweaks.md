# Curated reversible tweaks

Research for ezcleaner, 2026-12-26. Source data: ChrisTitusTech/winutil, MIT, commit
`aae45786e58737aa1eb8d6694d20100178a07895`, `config/tweaks.json` (69 entries) [W]. The JSON was
parsed as data only; no winutil script was run. This is read-only research: no registry values on
this machine were read or written.

User decision: the team chooses the final list. **Twelve proposals are adopted below** (A1–A12);
nothing else is offered in this pass. Candidate rules: closed list of typed registry values or a
documented API, no script, Microsoft-documented where possible, no loss of security or updates,
HKCU first, user-noticeable benefit.

Classes used in the 69-entry table:

- **adopt** — selected as one of the 12 final proposals.
- **advanced** — valid/reversible typed registry tweak, but not selected: admin/HKLM, niche,
  needs extra VM evidence, or broad side effects.
- **reject** — violates a rule: script/command/Appx/service action, security or update risk,
  hosts/network change, third-party download, accessibility/rollback loss, or no real benefit.

## 1. Classification of all 69 winutil entries

| # | winutil ID | Content | Class | Reason |
|---|------------|---------|-------|--------|
| 01 | `WPFTweaksActivity` | Activity History - Disable | advanced | HKLM policy DWords, admin/privacy-only; not final and fixed remove-entry undo is unsafe. |
| 02 | `WPFTweaksHiber` | Hibernation - Disable | reject | Uses `powercfg` script and changes hibernation/power behaviour; not registry-only. |
| 03 | `WPFTweaksWidget` | Widgets - Remove | reject | Removes Appx packages via script/process kill. |
| 04 | `WPFTweaksRevertStartMenu` | Start Menu Previous Layout | reject | Undocumented FeatureManagement override, version-fragile (winutil itself warns). |
| 05 | `WPFTweaksDisableStoreSearch` | Microsoft Store Search Results | reject | Script changes Store permissions/files; can affect Store function. |
| 06 | `WPFTweaksLocation` | Location Tracking - Disable | reject | Disables `lfsvc` service plus HKLM values; service change. |
| 07 | `WPFTweaksServices` | Services - Set to Manual | reject | Bulk service startup changes; explicitly rejected by default. |
| 08 | `WPFTweaksSvcHostSplitting` | svchost Splitting - Disable | reject | Script/hardware-dependent system tuning; not closed values. |
| 09 | `WPFTweaksBraveDebloat` | Brave Browser - Debloat | reject | HKLM browser policies, blocks Tor/extension ecosystem and disables security reporting. |
| 10 | `WPFTweaksDisableWarningForUnsignedRdp` | RDP Unsigned File Warnings | reject | Disables a security warning for unsigned RDP files. |
| 11 | `WPFTweaksEdgeDebloat` | Microsoft Edge - Debloat | reject | HKLM Edge policies/extension blocklist/security reporting; not HKCU. |
| 12 | `WPFTweaksConsumerFeatures` | ConsumerFeatures - Disable | advanced | HKLM CloudContent DWord, admin; plausible but not selected; VM/edition check. |
| 13 | `WPFTweaksTelemetry` | Telemetry - Disable | reject | Disables services, changes Defenders preferences via script; bulk/security-adjacent. |
| 14 | `WPFTweaksDeliveryOptimization` | Delivery Optimization - Disable | **adopt A12** | Single documented HKLM policy DWord; stops peering without blocking updates. |
| 15 | `WPFTweaksRemoveEdge` | Microsoft Edge - Remove | reject | Uninstalls Edge via script and winget restore. |
| 16 | `WPFTweaksDisableBitLocker` | BitLocker - Disable | reject | Script disables disk encryption; security loss. |
| 17 | `WPFTweaksUTC` | Date & Time - Set to UTC | advanced | Single HKLM QWord, documented dual-boot fix; niche admin tweak, not selected. |
| 18 | `WPFTweaksRemoveOneDrive` | Microsoft OneDrive - Remove | reject | Script uninstall/ACL changes and winget restore. |
| 19 | `WPFTweaksRemoveHomeAndGallery` | File Explorer Home and Gallery | advanced | No script but shell CLSID hacks/LaunchTo; needs VM and is not selected. |
| 20 | `WPFTweaksDisplay` | Visual Effects - Best Performance | reject | Requires script for binary `UserPreferencesMask`; many undocumented values/fixed undo. |
| 21 | `WPFTweaksReservedStorage` | Disable Reserved Storage | reject | DISM command; feature must be re-enabled before feature updates. |
| 22 | `WPFTweaksRestorePoint` | Restore Point - Create | reject | Script creates a restore point; not a reversible preference. |
| 23 | `WPFTweaksEndTaskOnTaskbar` | End Task With Right Click | **adopt A5** | Single documented HKCU DWord; official Microsoft config and support. |
| 24 | `WPFTweaksStorage` | Storage Sense - Disable | reject | Disables automatic cleanup; removes an OS benefit. |
| 25 | `WPFTweaksWindowsAI` | Windows AI - Disable/Remove | reject | Appx removal and policy script with SID/ACL work. |
| 26 | `WPFTweaksWPBT` | WPBT - Disable | advanced | Single HKLM DWord, but changes firmware executable policy; vendor/VM risk. |
| 27 | `WPFTweaksPreventDeviceMetadataFromNetwork` | Prevent Device Companion Apps | advanced | HKLM policy DWord, admin; plausible but not selected/VM. |
| 28 | `WPFTweaksRazerBlock` | Razer Auto-Install - Disable | reject | Script changes ACLs and driver-search/co-installer policy. |
| 29 | `WPFTweaksLogiBlock` | Logitech Auto-Install - Disable | reject | Script kills process and changes Program Files ACLs. |
| 30 | `WPFTweaksDisableNotifications` | System Tray Notifications | advanced | Per-user DWords, but disables all notifications including calendar; broad loss. |
| 31 | `WPFTweaksBlockAdobeNet` | Adobe URL Block List | reject | Downloads a hosts list and edits `drivers\etc\hosts`. |
| 32 | `WPFTweaksRightClickMenu` | Right-Click Menu Previous Layout | reject | Uses custom script (`Set-WinUtilClassicContextMenu`). |
| 33 | `WPFTweaksDiskCleanup` | Disk Cleanup - Run | reject | Runs cleanmgr and DISM `/ResetBase`; irreversible update-uninstall loss. |
| 34 | `WPFTweaksDeleteTempFiles` | Temporary Files - Remove | reject | Cleanup script; belongs to cleaner research, not reversible tweaks. |
| 35 | `WPFTweaksIPv46` | IPv4 Preferred | reject | TCP/IP stack registry change; network configuration. |
| 36 | `WPFTweaksTeredo` | Teredo - Disable | reject | Network change plus `netsh` script. |
| 37 | `WPFTweaksDisableSearchIndexing` | Windows Search Indexing - Disable | reject | Disables WSearch service plus script; service change. |
| 38 | `WPFTweaksDisableIPv6` | IPv6 - Disable | reject | Network adapter command plus TCP/IP registry; explicitly rejected by default. |
| 39 | `WPFTweaksDisableBGapps` | Background Apps - Disable | advanced | One HKCU DWord, but can break background sync/notifications; not selected. |
| 40 | `WPFTweaksDisableExplorerAutoDiscovery` | Explorer Auto Folder Discovery | reject | Custom script edits Bags/BagMRU shell state; warning about grouping loss. |
| 41 | `WPFToggleDetailedBSoD` | BSoD Verbose Mode | advanced | Two HKLM DWords, admin; only visible on crash; not selected. |
| 42 | `WPFToggleBatteryPercentage` | System Tray Battery Percentage | **adopt A6** | Single HKCU DWord; official Windows 11 battery-percentage feature. |
| 43 | `WPFToggleDarkMode` | Dark Theme for Windows | **adopt A3** | Two documented HKCU colour-mode DWords; user-visible and safe. |
| 44 | `WPFToggleShowExt` | File Explorer File Extensions | **adopt A1** | Single documented HKCU DWord; security/awareness benefit. |
| 45 | `WPFToggleHiddenFiles` | File Explorer Hidden Files | **adopt A2** | Single documented HKCU DWord; troubleshooting benefit. |
| 46 | `WPFToggleVerboseLogon` | Logon Verbose Mode | advanced | Documented HKLM policy DWord, admin; boot/logon-only diagnostic. |
| 47 | `WPFToggleNewOutlook` | New Outlook Version | reject | Office-specific policy values; not universal and mixed fixed undo. |
| 48 | `WPFToggleScrollbars` | Scrollbars Always Visible | **adopt A9** | Single HKCU DWord; documented Windows 11 accessibility preference. |
| 49 | `WPFMultiplaneOverlay` | Multiplane Overlay | reject | GPU/driver compatibility; no closed values in JSON/no `OriginalValue`. |
| 50 | `WPFToggleMouseAcceleration` | Mouse Acceleration | **adopt A10** | Three documented HKCU strings; precise pointing benefit. |
| 51 | `WPFToggleNumLock` | Num Lock on Startup | advanced | Needs `.DEFAULT` hive (admin) plus HKCU; partial/logon complexity. |
| 52 | `WPFToggleWindowSnapping` | Window Snapping | advanced | HKCU string, but legacy value may not control modern Snap Layouts; VM needed. |
| 53 | `WPFToggleStandbyFix` | S0 Sleep Network Connectivity | advanced | HKCU policy GUID DWord; undocumented power GUID, battery/network side effects. |
| 54 | `WPFToggleS3Sleep` | S3 Sleep | reject | HKLM ACPI/Modern Standby override; firmware/hardware risk. |
| 55 | `WPFToggleHideSettingsHome` | Settings Home Page | advanced | HKCU policy string; semantics/value naming unclear and low benefit. |
| 56 | `WPFToggleBingSearch` | Start Menu Bing Search | advanced | One HKCU DWord, but may be ignored by newer search policies; VM needed. |
| 57 | `WPFToggleLoginBlur` | Logon Screen Acrylic Blur | advanced | HKLM policy DWord, admin; cosmetic only. |
| 58 | `WPFToggleDisableLockscreen` | Lock Screen - Disable | reject | Removes lock-screen privacy layer via HKLM policy. |
| 59 | `WPFToggleStartMenuRecommendations` | Start Menu Recommendations | reject | HKLM PolicyManager/Explorer policies with Spotlight side effect; not HKCU. |
| 60 | `WPFToggleStickyKeys` | Sticky Keys | reject | Accessibility feature; changing Flags can break assistive use. |
| 61 | `WPFToggleTaskbarAlignment` | Taskbar Centered Icons | **adopt A7** | Single HKCU DWord; documented taskbar alignment preference. |
| 62 | `WPFToggleTaskbarSearch` | Taskbar Search Icon | advanced | HKCU DWord; enum/build differences and not selected. |
| 63 | `WPFToggleTaskView` | Taskbar Task View Icon | **adopt A8** | Single HKCU DWord; documented taskbar clutter control. |
| 64 | `WPFToggleGameMode` | Game Mode | **adopt A4** | Documented HKCU DWord; safe gaming-performance preference. |
| 65 | `WPFToggleLongPaths` | Enable Long Paths | **adopt A11** | Single documented HKLM DWord; fixes long-path failures; admin/reboot. |
| 66 | `WPFOOSUbutton` | O&O ShutUp10++ - Run | reject | Downloads and executes third-party executable. |
| 67 | `WPFchangedns` | DNS - Set to | reject | Network/DNS adapter change; no closed registry values. |
| 68 | `WPFAddUltPerf` | Ultimate Performance Profile | reject | Power-plan shell command, admin; laptop/thermal caution. |
| 69 | `WPFRemoveUltPerf` | Ultimate Performance Profile - Remove | reject | Same power-plan shell command, admin; not a typed preference. |

## 2. Final 12 proposals

Values are closed lists: if a machine has another type or value than the captured prior state, do
not coerce it; capture and restore the exact bytes/string/DWord or skip. Every proposal is opt-in
and reversible via the undo contract in section 3. `[U]` means verify in a disposable VM.

| # | Tweak + one-line justification | Exact key, type, values | Windows / apply | Admin | Source | Disposable-VM checks |
|---|--------------------------------|-------------------------|-----------------|-------|--------|----------------------|
| A1 | **Show file name extensions** — exposes real extensions to prevent disguised files and matches Microsoft's own dev configuration. | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced` → `HideFileExt` (REG_DWORD): `0` = show, `1` = hide. | Windows 10/11; Explorer restart (no sign-out). | No | [W], [1], [2], [4] | Prior absent/0/1; Explorer restart; both states match Settings/View; undo restores exact absence/value; no other Advanced values change. |
| A2 | **Show hidden items** — makes hidden files/folders/drives visible for troubleshooting. | Same key → `Hidden` (REG_DWORD): `1` = show hidden, `2` = hide (default; Microsoft reset value). Do not use `0`. | Windows 10/11; Explorer restart. | No | [W], [1], [2], [4] | Prior absent/1/2; hidden files/folders/drives visible; `ShowSuperHidden` untouched; Explorer restart; undo exact absence/value. |
| A3 | **Dark mode** — reduces eye strain in low light; documented light/dark colour mode. | `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize` → `AppsUseLightTheme` (REG_DWORD) and `SystemUsesLightTheme` (REG_DWORD): `0` = dark, `1` = light; set both. | Windows 10/11; Explorer restart or sign-out for full theme refresh. | No | [W], [5], [6] | Prior absent / light / dark / mixed; both app and system surfaces update after restart/sign-out; undo both exact values/absence; no theme/script files. |
| A4 | **Game Mode** — Microsoft-documented per-user gaming resource preference; safe toggle. | `HKCU\Software\Microsoft\GameBar` → `AutoGameModeEnabled` (REG_DWORD): `1` on, `0` off. Winutil also writes undocumented `AllowAutoGameMode`; leave it untouched in v1. | Windows 10 1703+ / Windows 11; no Explorer restart; takes effect on next game launch (sign-out/restart if not picked up `[U]`). | No | [W], [7], [8] | Prior absent/0/1; Settings > Gaming > Game Mode reflects it; check if `AllowAutoGameMode` is required; undo exact value/absence. |
| A5 | **End Task on taskbar right-click** — restores Task Manager's common action to the taskbar; documented Microsoft developer setting. | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings` → `TaskbarEndTask` (REG_DWORD): `1` enable, `0` disable; create key only if absent. | Windows 11 23H2+ (rolled out in 22H2 Moment 4/Insider 23466; Windows 10 skip); Explorer restart. | No | [W], [1], [3], [13], [14] | Key/value absent, 0, 1; Explorer restart; End Task appears and works; remove only key we created if empty; undo exact value/absence. |
| A6 | **Show battery percentage** — displays exact charge beside the tray battery icon; official Windows 11 feature. | Same `...\Explorer\Advanced` key → `IsBatteryPercentageEnabled` (REG_DWORD): `1` show, `0` hide. | Windows 11 24H2/25H2 with KB5067036 (builds 26100.7019/26200.7019) or later; older builds skip (feature absent). Explorer/taskbar refresh. | No | [W], [11], [12] | Test on supported build with a battery/VM device; pre-existing absent/0/1; Settings > Power & battery toggle sync; taskbar shows number after Explorer refresh; undo exact. |
| A7 | **Taskbar alignment (left/center)** — lets users put taskbar icons where they expect; documented taskbar setting. | Same `...\Explorer\Advanced` key → `TaskbarAl` (REG_DWORD): `0` left, `1` center. | Windows 11 only (Windows 10 skip); Explorer restart. | No | [W], [9] | Prior absent (defaults center), 0, 1; Explorer restart; Settings > Taskbar alignment matches; undo exact absence/value. |
| A8 | **Task View button** — show or hide Task View to declutter the taskbar; documented setting. | Same `...\Explorer\Advanced` key → `ShowTaskViewButton` (REG_DWORD): `1` show, `0` hide. | Windows 10/11; Explorer restart. | No | [W], [9], [10] | Prior absent (defaults shown), 0, 1; Explorer restart; Settings > Taskbar Task view reflects; undo exact absence/value. |
| A9 | **Always show scrollbars** — improves discoverability and accessibility by disabling auto-hide. | `HKCU\Control Panel\Accessibility` → `DynamicScrollbars` (REG_DWORD): `0` = always show scrollbars, `1` = auto-hide. | Windows 11 22H2+ (Windows 10 skip); sign-out/restart or app relaunch (`[U]` for Explorer-only). | No | [W], [10] | Supported/unsupported Windows builds; prior absent/0/1; Settings > Accessibility > Visual effects reflects; test scrollbars across apps; undo exact. |
| A10 | **Disable mouse acceleration ("Enhance pointer precision" off)** — gives precise pointer movement for gaming/design. | `HKCU\Control Panel\Mouse` → `MouseSpeed`, `MouseThreshold1`, `MouseThreshold2` (all REG_SZ): off = `"0"`, `"0"`, `"0"`; defaults documented as `"1"`, `"6"`, `"10"`. | Windows 10/11; sign-out/restart (or reopen Mouse Properties to apply; no Explorer restart). | No | [W], [15], [16], [17], [18] | Prior absent/default/other strings; pointer motion changes only after sign-out/restart; undo exact three strings/absence; no API/script side effects. |
| A11 | **Enable long paths** — removes MAX_PATH failures for long-path-aware apps; documented registry opt-in. | `HKLM\SYSTEM\CurrentControlSet\Control\FileSystem` → `LongPathsEnabled` (REG_DWORD): `1` enable, `0` disable (absence = disabled). | Windows 10 1607+ / Windows 11; elevated write; reboot may be required; app manifest `longPathAware` also required for effect. | Yes | [W], [1], [19] | Elevated snapshot; prior absent/0/1; reboot; test >260-char path with a longPathAware app; normal apps unaffected; undo exact value/absence (do not delete other FileSystem values). |
| A12 | **Delivery Optimization: HTTP only** — stops peer-to-peer uploads/cache sharing while keeping update downloads working via HTTP. | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization` → `DODownloadMode` (REG_DWORD): `0` = HTTP only, no peering. Other documented values: `1` LAN (default), `2` group, `3` Internet, `99` simple; never use `100` (deprecated). | Windows 10 1507+ / Windows 11; elevated write; no Explorer/sign-out; policy refresh/reboot for DO service. | Yes | [W], [20], [21] | Elevated snapshot; prior absent/0/1/2/3/99; restore exact; reboot/policy refresh; Windows Update still downloads via HTTP; peer uploads stop; note CSP table vs DO reference default wording `[U]`. |

Why these 12 and nothing else: the first ten are HKCU-only, documented settings with a direct,
user-visible benefit and no security/update cost; A11 and A12 are the only selected HKLM items
because the capability has no per-user equivalent and Microsoft documents the exact policy/value.
The remaining safe candidates are admin/niche, unverified shell/legacy values, or have side
effects; scripts, service/Appx removal, DNS/hosts/security changes are rejected.

## 3. Undo contract and winutil OriginalValue differences

### Required undo model (not winutil's fixed constants)

Before every write, capture **the actual prior state**: for each touched value record (a) whether
the key exists, (b) whether the value exists, and (c) its exact registry type and raw data. Record
"value absent" separately from a zero/empty value and record whether a key was created by us. If
any capture fails, skip the whole tweak; snapshot all values of multi-value tweaks atomically.
After writing, verify the target; on undo, restore the exact captured type/data or delete the value
if it was absent, then remove only keys we created if they are empty. Never delete a pre-existing
key and never restore a guessed default.

Winutil instead stores a **fixed `OriginalValue`** per entry in the JSON; its undo writes that
constant or `<RemoveEntry>` (delete the value). That is not a real prior state whenever the user
already chose a non-default value, had an explicit value equal to default, or had a different
policy value. All 12 proposals differ in at least one case:

| Proposal | winutil `OriginalValue` | Where that differs from a real prior state |
|----------|-------------------------|--------------------------------------------|
| A1 Show extensions | `HideFileExt = 1` | If user already showed extensions (`0`), undo hides them; if value was absent, undo creates `1` instead of restoring absence. |
| A2 Hidden items | `Hidden = 0` | Real default is `2` (Microsoft reset value), not `0`; user prior `1` or `2` is overwritten; absence is not restored. |
| A3 Dark mode | both theme values = `1` | If user was already dark (`0`) or had mixed/custom values, undo forces light; absent values are created instead of deleted. |
| A4 Game Mode | `AllowAutoGameMode=0`, `AutoGameModeEnabled=0` | Default is typically on (`1`/absent); undo turns Game Mode off for users who had it on; also wipes undocumented `AllowAutoGameMode` even though our change does not touch it. |
| A5 End Task | `<RemoveEntry>` for `TaskbarEndTask` | If value existed as `0` or `1`, undo deletes instead of restoring it; if key existed with other values, key must not be removed. |
| A6 Battery percentage | `<RemoveEntry>` | If user already enabled (`1`) or disabled (`0`) explicitly, undo deletes the value and changes prior state; should restore exact value/absence. |
| A7 Taskbar alignment | `TaskbarAl = 0` | Windows 11 default is center (`1`); undo moves a center user's taskbar left; absent prior should delete, not write `0`. |
| A8 Task View | `ShowTaskViewButton = 0` | Default is shown (`1`); undo hides it for users who had it shown; absence is not restored. |
| A9 Scrollbars | `DynamicScrollbars = 1` | User may already use always-visible (`0`); undo re-enables auto-hide; absent prior is created as `1`. |
| A10 Mouse acceleration | `0`, `0`, `0` for all three strings | Documented defaults are `"1"`, `"6"`, `"10"`; undo forces acceleration off for an accelerated user and creates `"0"` strings where values were absent. |
| A11 Long paths | `LongPathsEnabled = 0` | If prior was `1` (already enabled), undo disables it; if absent, undo creates `0` instead of restoring absence. |
| A12 Delivery Optimization | `<RemoveEntry>` for `DODownloadMode` | If a prior policy value existed (`0/1/2/3/99`), undo deletes it instead of restoring it; absence vs explicit `0` also differs. |

Other winutil entries have the same fixed-undo problem, even when their tweak direction is
rejected/advanced: **18 IDs** use `<RemoveEntry>` (`WPFTweaksActivity`, `RevertStartMenu`,
`BraveDebloat`, `DisableWarningForUnsignedRdp`, `EdgeDebloat`, `ConsumerFeatures`, `Telemetry`,
`DeliveryOptimization`, `RemoveHomeAndGallery`, `EndTaskOnTaskbar`, `WindowsAI`, `WPBT`,
`PreventDeviceMetadataFromNetwork`, `DisableNotifications`, `WPFToggleBatteryPercentage`,
`WPFToggleNewOutlook`, `WPFToggleS3Sleep`, `WPFToggleDisableLockscreen`); **33 IDs** contain
fixed non-remove `OriginalValue`s (`WPFTweaksHiber`, `Location`, `UTC`, `Display`, `RestorePoint`,
`Storage`, `RazerBlock`, `DisableNotifications`, `IPv46`, `Teredo`, `DisableIPv6`,
`DisableBGapps`, `DetailedBSoD`, `DarkMode`, `ShowExt`, `HiddenFiles`, `VerboseLogon`,
`NewOutlook`, `Scrollbars`, `MouseAcceleration`, `NumLock`, `WindowSnapping`, `StandbyFix`,
`HideSettingsHome`, `BingSearch`, `LoginBlur`, `StartMenuRecommendations`, `StickyKeys`,
`TaskbarAlignment`, `TaskbarSearch`, `TaskView`, `GameMode`, `LongPaths`); `WPFMultiplaneOverlay`
has no `OriginalValue` metadata; **19 IDs** have no registry data at all (`WPFTweaksWidget`,
`DisableStoreSearch`, `Services`, `SvcHostSplitting`, `RemoveEdge`, `DisableBitLocker`,
`RemoveOneDrive`, `ReservedStorage`, `LogiBlock`, `BlockAdobeNet`, `RightClickMenu`,
`DiskCleanup`, `DeleteTempFiles`, `DisableSearchIndexing`, `DisableExplorerAutoDiscovery`,
`WPFOOSUbutton`, `WPFchangedns`, `WPFAddUltPerf`, `WPFRemoveUltPerf`). Counts overlap because
`DisableNotifications` and `NewOutlook` mix both fixed and remove-entry values.

## 4. Disposable-VM test protocol (for every adopted tweak)

1. Snapshot the VM; record exact pre-state of each key/value (type/data) or absence. Test a
   fresh profile (values absent), a user with the opposite setting, and a machine where the key
   itself is absent for A5.
2. Run the tweak elevated where required; verify the exact target type/data in the registry and
   the user-visible Settings/UI surface after the stated apply step (Explorer restart, sign-out,
   reboot, or next launch).
3. Exercise the effect (hide/show extensions, dark/light, Taskbar alignment, Task View, Game
   Mode/End Task, scrollbars, pointer motion, long path, and Windows Update HTTP download for
   A12). Confirm no security/update/DNS/service change occurred.
4. Undo and compare registry state and UI to the snapshot byte-for-byte/type-for-type; verify
   absent values remain absent, created empty keys are removed, and pre-existing keys remain.
5. Repeat with an existing non-default prior value to prove fixed `OriginalValue` was not used;
   test on the oldest and newest supported Windows builds (including Windows 10 for A1–A4, A8,
   A10 and Windows 11 22H2/23H2/24H2/25H2 where applicable).

## Sources

- [W] winutil source at reviewed commit — https://github.com/ChrisTitusTech/winutil/blob/aae45786e58737aa1eb8d6694d20100178a07895/config/tweaks.json
- [1] Microsoft Learn, "Advanced Windows Settings" — https://learn.microsoft.com/en-us/windows/advanced-settings/
- [2] Microsoft WindowsDeveloperConfig, `registry-explorer.ps1` — https://github.com/microsoft/WindowsDeveloperConfig/blob/main/src/windows-dev-config/steps/registry-explorer.ps1
- [3] Microsoft WindowsDeveloperConfig, `registry-taskbar-search.ps1` — https://github.com/microsoft/WindowsDeveloperConfig/blob/main/src/windows-dev-config/steps/registry-taskbar-search.ps1
- [4] Microsoft Support, "File Explorer in Windows" — https://support.microsoft.com/en-us/windows/experience/fileexplorer/file-explorer-in-windows
- [5] Microsoft Support, "Personalize your Colors in Windows" — https://support.microsoft.com/en-us/windows/experience/personalization/personalize-your-colors-in-windows
- [6] Microsoft Learn, "Reference for Windows 11 and Windows 10 settings" — https://learn.microsoft.com/en-us/windows/apps/develop/settings/settings-common
- [7] Microsoft Learn, "Reference for Windows 11 settings" — https://learn.microsoft.com/en-us/windows/apps/develop/settings/settings-windows-11
- [8] Microsoft Support, "Use Game Mode while gaming on your Windows device" — https://support.microsoft.com/en-us/windows/using-game-mode-on-your-pc-5c94107e-a537-206e-e9e9-20600523bc43
- [9] Microsoft Support, "Customize the Taskbar in Windows" — https://support.microsoft.com/en-us/windows/experience/personalization/customize-the-taskbar-in-windows
- [10] Microsoft Support, "Make it easier to focus on tasks" — https://support.microsoft.com/en-us/accessibility/windows/make-it-easier-to-focus-on-tasks
- [11] Microsoft Support, KB5067036 (battery percentage feature) — https://support.microsoft.com/en-us/servicing/os/windows-11/2025/10/october-28-2025-kb5067036-os-builds-26200-7019-and-26100-7019-preview
- [12] Windows Insider Blog, Build 27802 (battery percentage) — https://blogs.windows.com/windows-insider/2025/02/28/announcing-windows-11-insider-preview-build-27802-canary-channel
- [13] Windows Developer Blog, "New experiences designed to make every developer more productive on Windows 11" (End Task) — https://blogs.windows.com/windowsdeveloper/2023/09/26/new-experiences-designed-to-make-every-developer-more-productive-on-windows-11
- [14] Windows Insider Blog, Build 23521 (End Task no longer requires Developer Mode) — https://blogs.windows.com/windows-insider/2023/08/10/announcing-windows-11-insider-preview-build-23521
- [15] Microsoft Learn, `MouseSpeed` — https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978664(v=technet.10)
- [16] Microsoft Learn, `MouseThreshold1` — https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978665(v=technet.10)
- [17] Microsoft Learn, `MouseThreshold2` — https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978667(v=technet.10)
- [18] Microsoft Support, "Change mouse settings" — https://support.microsoft.com/en-us/windows/hardware/input-devices/change-mouse-settings
- [19] Microsoft Learn, "Maximum Path Length Limitation" — https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation?tabs=registry
- [20] Microsoft Learn, DeliveryOptimization Policy CSP (`DODownloadMode`) — https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-DeliveryOptimization
- [21] Microsoft Learn, "Delivery Optimization reference" — https://learn.microsoft.com/en-us/windows/deployment/do/waas-delivery-optimization-reference

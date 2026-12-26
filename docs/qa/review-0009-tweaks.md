# Review 0009: curated reversible tweaks

Verdict: FAIL
Reviewed-Commit: e106e33584652aa657f5a49997b89c93df5d0e96

Independent review of `docs/research/tweaks.md`, 2026-12-26. Line numbers (L) refer to that file.
`[I]` is reviewer inference. Nothing was written to the registry.

## Findings

| ID | Severity | Line | Finding and required change |
|----|----------|------|------------------------------|
| T1 | High | 124-132 | Undo never compares the current value with the one we applied, so it overwrites a later change made by the user, Settings or another program. Restore only when type and data still equal the applied state (value by value), else refuse and report, as `docs/safety.md` S13 on branch docs/safety requires. Also state: save and flush the record before writing; how a partial multi-value write rolls back; records are bound to the user's SID and written by the unelevated process. |
| T2 | High | 112 | A10 writes three raw strings although `SystemParametersInfo` `SPI_GETMOUSE` / `SPI_SETMOUSE` with `SPIF_UPDATEINIFILE \| SPIF_SENDCHANGE` is documented and applies at once. A raw write leaves the running session on the old values, so the Mouse dialog or another caller can write them back `[I]`. Use the API; record value absence separately and restore it by deleting. "Reopen Mouse Properties to apply" is unsupported. |
| T3 | High | 103-104 | A1 and A2 write `HideFileExt` and `Hidden` although `SHGetSetSettings` (`SSF_SHOWEXTENSIONS`, `SSF_SHOWALLOBJECTS`) is documented, and Microsoft's own script cited as [2] uses it to reset both. Use it, keeping the registry only to record and restore absence. Microsoft notes the function may change in later versions. |
| T4 | High | 108, 111, 116 | The values for A6 (`IsBatteryPercentageEnabled`) and A9 (`DynamicScrollbars`) appear in none of the fetched Microsoft sources; only winutil names them. L116 calls all ten "documented settings". [10] and [11] document the Settings toggles only. Drop both. |
| T5 | Medium | 109-110 | [7] does not document the proposed `TaskbarAl` / `ShowTaskViewButton` DWORDs. It lists a subkey of that name holding a `REG_SZ` `SystemSettings_DesktopTaskbar_*` value. Mark the DWORD names, values and defaults as inferred and require a VM proof. |
| T6 | Medium | 103-110 | "Explorer restart" is the apply step for A1, A2, A5, A7, A8. Killing Explorer closes windows and can interrupt a running copy or move. Forbid it: notify the shell, or say the change applies at next sign-out. Which tweaks refresh live is unverified. |
| T7 | Medium | 106 | A4 has no noticeable benefit: Game Mode is normally already on (L144 says so), so the only action is to turn it off or restate the default. The default and "1703+" are not in [7]; [8] could not be read. Drop. |
| T8 | Medium | 105 | A3 has no documented setter and a raw write does not notify running apps `[I]`. Specify the notification, verify it in a VM, and skip while a contrast theme is active `[I]`. Theme changes and theme sync can overwrite both values, so T1 applies. |
| T9 | Low | 97-99, 132 | Missing: skip when a Group Policy controls the setting `[I]`, and refuse when the process runs as a different user from the interactive one, or `HKCU` is the wrong hive `[I]`. "Snapshot atomically" is not available for separate registry writes without a transaction. |
| T10 | Low | 114 | A12 (not v1): the CSP page gives default 0, the reference gives LAN (1), and the CSP limits the policy to Pro, Enterprise, Education and IoT editions. Record the edition limit. Calling 1 "default" is unresolved. |

## Entry by entry

"Primary" means a Microsoft page or script fetched in this review. Types on this machine
(Windows 11 build 26100) were read by name only and prove neither meaning nor defaults.

| ID | Key, name, type, values | Defaults, versions, apply, admin | This machine |
|----|--------------------------|----------------------------------|--------------|
| A1 | `HideFileExt` 0/1: Microsoft script [2] | Default, versions, Explorer restart: inferred. No admin | DWORD |
| A2 | `Hidden` 1/2: script [2] (reset 2) | Same; "never 0" is judgement | DWORD |
| A3 | Both values, DWORD 0/1: documented [6] | Default, versions, apply: inferred | DWORD |
| A4 | `AutoGameModeEnabled` DWORD 0/1: documented [7] | Default, 1703+, apply: unverified | DWORD |
| A5 | `TaskbarEndTask` = 1: Microsoft script [3]; [1] names the toggle | 0 value, build floor, apply: unverified; [13], [14] blocked | absent |
| A6 | Name unsupported | Feature and builds 26100.7019 / 26200.7019 [11], rolled out gradually; [12] blocked | absent |
| A7 | DWORD inferred (T5); 0 left, 1 center stated by [7] | Center is default [9]; Windows 11 only and apply: inferred | absent |
| A8 | DWORD inferred (T5) | Toggle documented [9], [10]; default, apply: inferred | DWORD |
| A9 | Name unsupported | 22H2+, sign-out: unverified. `UISettings.AutoHideScrollBars` is read-only | absent |
| A10 | Three `REG_SZ`; defaults 1, 6, 10; off 0, 0, 0: documented [15]-[17] (Windows 2000 pages) | Windows 10/11, sign-out: inferred | REG_SZ |
| A11 | DWORD, 1 enables, 1607+, manifest needed, reboot may be needed: documented [19] | Elevation: standard for HKLM. Not v1 | not read |
| A12 | Policy key and 0/1/2/3/99/100: documented [20]; value name from [W] | See T10. Not v1 | not read |

The table of winutil `OriginalValue`s for A1-A12 (L139-152) matches `tweaks.json`.

## Security, updates, accessibility

No adopted entry was found to weaken security or updates. A1 improves security. A2 exposes
hidden files to accidental deletion but leaves protected system files hidden. A9 would help
accessibility, but see T4. A10 and A3 change input and appearance only; see T8 for contrast
themes. A12 stops peering and does not block updates.

## Recommendation

Not all ten are worth shipping.

- **Keep:** A1, A2, A3, A10 (with T2, T3, T8 applied).
- **Keep only after a VM proves the value and a live refresh:** A5, A7, A8.
- **Drop:** A4 (T7), A6 and A9 (T4).
- A11 and A12 stay out of v1.

## Commands and environment

- `git diff --stat` from the merge base: only `docs/research/tweaks.md` added.
- Cited sources fetched into the session scratchpad. [12]-[14] returned 403 and [8] needs
  JavaScript. Also read: `SystemParametersInfoW`, `SHGetSetSettings`, `SHELLSTATE`,
  `mouse_event` and `UISettings.AutoHideScrollBars` on Microsoft Learn.
- Registry: `Get-Item` value names and types only. No writes.
- `just check-all` not run: the change is one Markdown file.
- Windows 11 Pro 10.0.26100.

## Pending evidence

VM checks for T5, T6, T8 and every apply step. No tweak code exists, so T1-T3 have no
regression yet; the tweak spec should add them with a fake registry.

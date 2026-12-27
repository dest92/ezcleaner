# The four settings

The rules are in [safety.md](safety.md#settings-and-startup-entries). This page fixes the values, the record and the states. Startup entries are not implemented.

## Exact values

All under `HKCU`. The table is `core/tweak.blood`; nothing outside it can be written. A key is never created or deleted, so a missing key skips the setting.

| Setting | Key and value | Type | On | Accepted before | Source |
| --- | --- | --- | --- | --- | --- |
| Show extensions | `Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced` `HideFileExt` | `REG_DWORD` | 0 | absent, 0, 1 | [Microsoft script](https://github.com/microsoft/WindowsDeveloperConfig/blob/main/src/windows-dev-config/steps/registry-explorer.ps1) |
| Show hidden items | same key, `Hidden` | `REG_DWORD` | 1 | absent, 0, 1, 2 | same script. `ShowSuperHidden` is never touched |
| Dark mode | `Software\Microsoft\Windows\CurrentVersion\Themes\Personalize` `AppsUseLightTheme`, `SystemUsesLightTheme` | `REG_DWORD` | 0, 0 | absent, 0, 1 | [settings reference](https://learn.microsoft.com/en-us/windows/apps/develop/settings/settings-common) |
| Mouse acceleration off | `Control Panel\Mouse` `MouseSpeed`, `MouseThreshold1`, `MouseThreshold2` | `REG_SZ` | "0" each | absent, or 1 to 4 decimal digits | [speed](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978664(v=technet.10)), [threshold 1](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978665(v=technet.10)), [threshold 2](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-2000-server/cc978667(v=technet.10)) |

`SHGetSetSettings`, proposed in the research, is not used: it can change more than these values, so an exact undo could not be promised.

**Skipped** with its reason: elevated app, missing key, other type or data, unreadable value or record, another user's record, a contrast theme (dark mode), or one of these [policies](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-controlpaneldisplay) under `Software\Microsoft\Windows\CurrentVersion\Policies` in `HKCU` or `HKLM`: `Explorer\NoFolderOptions` ([Explorer](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer)), `Explorer\NoThemesTab`, `System\NoDispAppearancePage`, `System\NoColorChoice`. We found no policy for mouse acceleration.

**To see it:** Explorer settings, open a new File Explorer window, or sign out. Dark mode, reopen programs that stay light. Mouse, at once through [`SPI_SETMOUSE`](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow); if Windows refuses, or a value goes back to being absent, sign out. Explorer is never restarted.

## Record

`L\ezcleaner\settings` is 4,096 bytes, checked and held like the journal. Looking at the settings creates neither the file nor its folder: it is opened only if it exists, and a missing one reads as empty. The first change creates it, after the lock and the elevation were checked. If another file appeared there meanwhile, the change is refused and that file stays as it is. It has two slots of 512 bytes for each setting. A record fills one sector: version, number, setting, state, user SID, and for each value its presence, type and bytes before and after, with a checksum. The slots are written in turn and flushed, with the same code as the pages of the journal, so the last record always survives. The whole file is reserved with unused records before the first change, so an empty slot is damage. Only an empty or missing file means that nothing was changed. One that looks like a cut first write, such as all zeros, may be all that is left of an earlier value, so it is damaged.

| Last record | Means | At the next start | The user can |
| --- | --- | --- | --- |
| none, `Closed` | Nothing of ours is in place | nothing | turn it on |
| `Open` | A change or an undo was cut short | `recover` puts the earlier values back, once | undo |
| `On` | All values were written, read back and flushed | nothing | undo |
| `Stuck` | Putting back failed, or a slot is damaged | reported, never tried alone | undo |
| `Damaged` | No record can be used, so an earlier value may be lost | reported | `forget_setting` |

- **On or changed:** the record alone never says On. Each look reads the values once: all ours is `On`, anything else is `Changed` with what is there now, and a value that cannot be read, or a policy, gives its reason. Looking writes nothing, and undo asks as below.
- **Turn on:** checks, read, `Open`, then write and read back each value, [`RegFlushKey`](https://learn.microsoft.com/en-us/windows/win32/api/winreg/nf-winreg-regflushkey), `On`. Any failure puts the values back in reverse order.
- **Undo:** `Open`, put back in reverse order, read back, flush, `Closed`. A value that is neither ours nor the earlier one changes nothing: the user is asked whether to restore it or keep it, and the answer holds only for the values shown.
- **Damaged:** the setting cannot be changed or undone until the user confirms `forget_setting`, which empties its two slots and leaves Windows and the other settings as they are. A short file is judged as a whole, one of full size setting by setting: there, a setting with two sound unused records counts as never changed. So `forget_setting` in a short file first turns all of it to zeros, as the reset below does, and the others stay `Damaged`. A file that is longer is refused.
- **Refused as a whole:** a short file that is no cut first write. No setting can be read, changed or undone. `SettingsReset` asks once, with a ticket that holds for one try. It overwrites the short file with zeros, flushes, and only after that brings it to full size. So a cut leaves the file refused or damaged, and never makes an old record count again. Afterwards every setting is `Damaged`: its earlier value is unknown, also when the short file still held it. Windows stays as it is. A sound, new, longer or unreadable file is never reset, nor one of full size, where each setting has its own `forget_setting`.

**Lock:** `SETTINGS_UNLOCKED` in `platform/registry.blood` is false. Every call that writes, flushes or announces checks it first. Only the Orchestrator turns it.

**Accepted risk:** the registry has no compare-and-write. A change made between our last read and our write is lost.

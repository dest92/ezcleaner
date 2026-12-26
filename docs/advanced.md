# Advanced cleanup

**Not approved. Nothing here may be implemented yet.** v1 is [safety.md](safety.md) and has no elevated code. An item leaves this page only after the open work is closed, a disposable VM proves its scope, and a review passes.

## Candidate items

Each would start unchecked, outside the main button, with its own warning and confirmation.

| Item | Warning | Mechanism |
| --- | --- | --- |
| Previous Windows | You can no longer go back to the previous version and may lose files outside the personal folders we checked. | `Previous Installations` handler, `setupcln.dll`. Scope unknown |
| Windows Update leftovers | Installed updates may no longer be removable. | `Update Cleanup` handler, `scavengeui.dll`. Never `/ResetBase` |
| Delivery Optimization | Windows downloads the files again if needed. | `Delivery Optimization Files` handler, `domgmt.dll` |
| Memory dumps | Every top-level `%WINDIR%\*.dmp` file is lost. | `System error memory dump files` handler, `dataclen.dll`, `0x23C` |
| Minidumps | `*.dmp` files and folders under `%WINDIR%\Minidump` are lost, with their contents. | `System error minidump files` handler, `dataclen.dll`, `0x27D` |
| Recycle Bin | Those files cannot be recovered. | `SHQueryRecycleBinW`, then `SHEmptyRecycleBinW` for one drive and the same user. Never walk `$Recycle.Bin` |
| Prefetch | Apps may open slower until Windows rebuilds the cache. | Our engine: direct children of `Windows\Prefetch` matching `^[A-Z0-9][A-Z0-9_. -]*-[0-9A-F]{8}\.pf$` |
| Windows Temp | Temporary diagnostics are lost. | Our engine, 7 days |

Never offer Windows Error Reporting (its key also runs `wermgr.exe -purgestores`), the mixed `Temporary Files` handler, `DownloadsFolder`, personal folders, registry cleaning, raw WinSxS or Installer deletion, restore points or event logs.

Handlers run in process through [`IEmptyVolumeCache`](https://learn.microsoft.com/en-us/windows/win32/api/emptyvc/nn-emptyvc-iemptyvolumecache), one named key on one volume. Never use `cleanmgr`, `StateFlags*` or external commands. The registrations above were read on build 26100; none was run. Handlers report amounts, not files, so the preview must say: "Windows decides the final contents. Files added after preview may be lost."

## Draft boundary

- The app stays unelevated. A separate minimal helper under Program Files asks for UAC for one item, then exits. Its only input is an item ID and a ticket: no path, pattern, command or configuration.
- Before UAC, check the helper image and its folders. A check inside the helper runs [too late](https://learn.microsoft.com/en-us/windows/win32/dlls/dynamic-link-library-search-order) to stop a planted DLL. A build gate over `llvm-readobj --coff-imports` rejects UI, graphics and dynamic C runtime imports.
- The helper resolves, scans and checks the item itself, shows the final preview and takes the confirmation that counts. UAC consent alone is not enough.
- `isolated` in [core](architecture.md#decision-core) means that no program with fewer rights can change the target until it is gone. Trusted owners are SYSTEM, TrustedInstaller and Administrators.

## Open work

| ID | Problem | Proposed fix | Eval |
| --- | --- | --- | --- |
| B1 | The helper check rejects every PC: on a default `C:\`, Authenticated Users may add folders | Keep the full list of forbidden rights for the image and its own folder. On higher ancestors forbid only delete, delete child, `WRITE_DAC` and `WRITE_OWNER` | The default `C:\` descriptor passes; delete child for Users fails |
| B2 | Windows Temp lets users add files by design, so it is never isolated. For Prefetch, no API proves that older handles are gone: an attribute or `WRITE_DAC` handle survives an exclusive open | Drop Windows Temp. For Prefetch accept a trusted owner and DACL on file and folders, pins and an exclusive open; record older metadata handles as a residual | Default descriptors of both folders; user owner; inherited write |
| B3 | Previous Windows is always refused: personal folders hold `desktop.ini` and compatibility junctions | Ignore a regular `desktop.ini` and the standard junctions by exact name and target, never followed. Any other file, link or unreadable folder refuses, with its path. Check inside the helper, because other profiles are unreadable without elevation | A fresh profile passes; one document or unknown link refuses |
| I7 | Emptying the user's own Recycle Bin does not need the helper | Consider an unelevated route. It changes `allow` and the Lean model | Policy vectors |
| Q1 | The helper cannot recognize a forged ticket and has no way to learn who called it or to return a result | Treat local confirmation as the control. Define the caller check and the result channel. A standard user who enters an administrator's password is another user: say that Advanced is unavailable | Stub helper |
| Q2 | "Release manifest" and "system dialog" are undefined | Name where the manifest lives and why it is trusted, and a dialog that shows a long list | Stub helper |

## Invariants kept for later

| ID | Must hold |
| --- | --- |
| S10 | Elevated engine work requires `isolated` through the deletion |
| S15 | An elevated item requires a protected helper and its own local confirmation |
| S16 | A handler stays within one confirmed category and volume; any change of estimate needs a new preview |
| S17 | Previous Windows requires complete personal-folder checks, before the offer and before the run |

Inputs from the first review are t0004, t0009 and t0010 in [regressions](../regressions/review-0003.md).

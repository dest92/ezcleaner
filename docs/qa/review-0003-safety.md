# Review 0003: Windows safety contract

Verdict: FAIL
Reviewed-Commit: 49924d5a03763ea3ae57210c4b0e911e8f10dfab

Reviewed `docs/safety.md`, `docs/architecture.md`, ADR 0001 and the `safe-deletion` skill against decisions D1 to D5. All passes were completed despite the blockers, so this list is meant to be whole. Nothing was cleaned, elevated or invoked: probes wrote only in new temporary folders, and real folders were only listed.

## Findings

### F1 [blocker] `docs/safety.md:105` a file outside the allowed root can be deleted

"Hold ancestors without write/delete sharing" does not name the access of that handle. Windows applies share modes only when the handle has read, write, execute or delete access. Probe, with the folder held while another program works:

| Ancestor access and sharing | Folder can be moved away | Other programs can save by rename in it |
| --- | --- | --- |
| `FILE_READ_ATTRIBUTES`, share read (fits the text) | **yes** | yes |
| plus `FILE_LIST_DIRECTORY`, share read (fits the text) | no | **no, error 32** |
| plus `FILE_LIST_DIRECTORY`, share read and write | no | yes |

- **Scenario A.** `Temp\project` is held as in row 1. The user moves it to `Documents`. The handle-relative open of `thesis.txt` succeeds; ID, times and attributes equal the snapshot, because moving a parent does not touch the child. Disposition succeeds and `Documents\project\thesis.txt` is gone. Reproduced in a temporary folder. S02, S03 and S09 do not list this case.
- **Scenario B.** As in row 2, any program that saves with write-then-rename directly in a held folder fails while a row is processed. The chain includes the profile folder, `AppData\Local` and, elevated, `Windows`.
- **Fix.** Require `FILE_LIST_DIRECTORY` or `FILE_TRAVERSE` on every ancestor, with read and write sharing but no delete sharing, opened before the chain is verified. Add "a parent is moved out of the root" to S09.
- **Eval:** `t0003`, both scenarios on NTFS.

### F2 [blocker] `docs/safety.md:37` "Previous Windows" can delete personal files without saying so

- **Scenario.** `Windows.old` holds `Users\<name>\Documents`, `Pictures` and `Desktop`; Microsoft [tells users to recover files from there](https://support.microsoft.com/en-us/windows/deployment/install-upgrade/retrieve-files-from-the-windows-old-folder-after-a-windows-upgrade). A user who has not copied them yet reads only "You can no longer go back to the previous version", confirms, and loses them for good. The preview shows a category and an amount. S03 covers only the engine, so nothing stops this, although line 46 says personal folders are never offered.
- **Fix.** Look, read-only, for files in the personal folders under `Windows.old\Users`. If any exist, or the check fails, refuse, or state it in the warning and require a separate confirmation. The sentence comes from D3, so the Orchestrator must change it there too.
- **Eval:** `t0004`, a fake `Windows.old` with and without a document.

### F3 [major] `docs/safety.md:25` "not open" is taken as "not in use"

- **Running program.** A program unpacked in Temp has been running for 8 days. In the probe its open `code.dll` was refused with error 32, while `data.json` beside it was deletable. The program is left half deleted. Age and sharing are judged per file only.
- **Pending restart.** Installers leave files in Temp and register them in [`PendingFileRenameOperations`](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-movefileexa). They are closed and can be older than 7 days. Deleting a source breaks the update at the next start. The contract does not mention this list. Not reproduced: writing it needs elevation.
- **Active caches.** "Skip active app caches" has no definition and no S row, so nothing tests it. These caches have a minimum age of 0.
- **Fix.** Skip a whole first-level Temp folder when anything in it is busy or recent; skip paths in the pending list, and everything if it cannot be read; define "active" (for example, the owning program is running) and give it an S row.
- **Eval:** `t0005` busy sibling, `t0006` pending list, `t0007` active cache.

### F4 [major] `docs/safety.md:97` a clock that is ahead removes the only protection of Temp

- **Scenario.** The clock is 8 days ahead, by a wrong manual date or a bad firmware clock. A file saved an hour before the error is now `Week`, and `allow` accepts it. Only missing or future file times and "clock rollback" are rejected, and rollback is not defined: compared with what?
- **Fix.** Between scan and clean, compare elapsed wall time with elapsed monotonic time and stop on a difference. For a clock already wrong at scan, name a plausibility check or list it as an accepted residual next to the stream race.
- **Eval:** `t0008`, wall clock +8 days before the scan and between scan and clean.

### F5 [major] `docs/architecture.md:84` "a protected binary" has no check, test or consequence

- **Scenario.** The app runs from `Downloads`. A process without elevation puts `dxgi.dll` beside it. The user approves UAC for an Advanced item and the planted DLL loads elevated. The current executable imports `d3d12`, `dxgi`, `dwmapi`, `DWrite`, `dcomp` and `VCRUNTIME140` at load time; none is in this machine's KnownDLLs, and the [application folder is searched before the system folder](https://learn.microsoft.com/en-us/windows/win32/dlls/dynamic-link-library-search-order). Any check inside the elevated process runs too late. D1 puts this attacker in scope. Not executed, because that needs elevation.
- **Fix.** State where the elevated image must live (a folder that only administrators can write, for the file and every ancestor), who puts it there, and that Advanced is unavailable otherwise. Consider a small elevated binary without the UI and its imports. Add a writable image folder and a planted DLL to S15.
- **Eval:** `t0009`, plus a gate over the import table.

### F6 [major] `docs/safety.md:67` nobody can implement `isolated`

- **Scenario.** S10 requires proof that weaker writers are excluded, but no step says how to obtain it. A reader of the DACL alone would accept a file owned by a standard user, who can always rewrite its DACL. A strict reader always answers "unproven", and Prefetch and Windows Temp can never be cleaned.
- **Fix.** Define it: owner and effective DACL of the leaf and of every ancestor below the volume root, which rights disqualify (write, append, attributes, delete, `WRITE_DAC`, `WRITE_OWNER`, delete child), and which owners are trusted. Say what remains for handles opened before the check.
- **Eval:** `t0010`, injected descriptors, including a user-owned file with a clean DACL.

### F7 [minor] `docs/safety.md:109` the directory rule rejects every empty directory

`FileStreamInfo` on an ordinary empty directory fails with error 38 (probe), and "skip incomplete queries" makes that a skip. **Fix:** for directories, error 38 means "no named stream"; every other error skips. **Eval:** `t0011`.

### F8 [minor] `docs/architecture.md:52` the user cannot choose within Main

`Choice.Main` has no selection, and `clean` takes only a ticket. S14 and step 4 speak of an edited selection that the interface cannot express, so a user cannot clean Temp and keep the browser cache. **Fix:** add a closed set of Main rules to `Choice`. **Eval:** `t0012`.

### F9 [minor] `docs/architecture.md:56` a skip reason is text

`Skipped { reason: str }` breaks the decision that reasons are a closed enum. **Fix:** an enum. **Eval:** `gate: architecture`, shown to fail on this definition.

## Can the v1 categories be cleaned?

Listing only, on this machine. "Yes" means that no rule of the contract blocks the category; no deletion was tried.

| Category | Result |
| --- | --- |
| User Temp files | Yes. 20,786 of 27,429 files are older than 7 days by creation and write time (1,342 MB). No extra streams in a sample of 3,000 |
| Empty directories | No, see F7. After F7, a directory emptied by a clean waits 7 more days in Temp, because its times change |
| Chrome and Edge `Cache_Data`, Discord `GPUCache`, `D3DSCache` | Yes. All four folders exist. While the program runs, see F3 |
| Thumbnails | Yes. Restart Manager reported none of the 15 files in use |
| NuGet `v3-cache` | Not present here, so unverified |
| Prefetch, Windows Temp | Not until F6 is fixed. Their ACLs cannot be read without elevation |
| Windows-managed items | Unverified by design: no handler may be run here |

## What held

- The published `core` snippet compiles. My own test over all 1,280 inputs found 11 allowed, and S01, S07, S08 and the pure part of S10 hold for each of them.
- A view still mapped after its handle was closed blocks the exclusive open with error 32, as S11 requires.
- Reading roots from known folders, rejecting reparse points in every component and the closed argument of the elevated run resisted the environment, junction and argument attacks I tried on paper.
- The accepted stream race follows D1.

## Questions, not findings

- Windows-managed actions delete what exists at execution, including items recycled after the last query. The contract discloses it, but AGENTS.md says "Nothing is removed without a preview of the same items". Should AGENTS.md name the exception?
- Two flushes per file cost 0.79 ms each here: about 33 s for the Temp files above and 158 s for 100,000. Is that acceptable, or may intents be flushed in groups?

## Commands

On an export of the reviewed commit: `blood check`, `blood lint`, `blood test` and `python scripts/tests/test_integrate.py`, all with exit code 0. `just check-all` itself was not run; these are its four steps. The NTFS probes were C# calls from PowerShell to `CreateFileW`, `NtCreateFile`, `MoveFileExW` and `SetFileInformationByHandle`. Environment: Windows build 26100 x64, NTFS, not elevated, Blood 0.0.23.

Pending evidence: everything that needs elevation or a virtual machine (F5 end to end, real ACLs for F6, handler scope), and committed regressions for S01 to S16.

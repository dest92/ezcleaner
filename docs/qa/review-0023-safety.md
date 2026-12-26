# Review 0023: Windows safety contract v1 recheck

Verdict: PASS
Reviewed-Commit: 1ff23b869ebb02361cfd22ddf40960283d986d92

2026-12-26. Rechecked `docs/safety.md`, `docs/architecture.md`, `.claude/skills/safe-deletion/SKILL.md` and `regressions/review-0010.md` against review 0014 (`544ce1b..1ff23b8`). B1, B2, B3, B4.1–B4.3, I1 and I2 are closed, all repeated Windows 11 build 26100 TempDir probes match the revised text literally, and no new safety hole or contradiction was found.

## Repeated native probes (TempDir, Windows 11 build 26100 NTFS)

| Probe (literal `1ff23b8` flags) | Result |
| --- | --- |
| `NtCreateFile` on a directory with `FILE_DIRECTORY_FILE \| FILE_OPEN_REPARSE_POINT \| FILE_OPEN_NO_RECALL` | Fails with `0xC000000D` (`STATUS_INVALID_PARAMETER`), confirming the contract note |
| `NtCreateFile` without `FILE_DIRECTORY_FILE` (`FILE_OPEN_REPARSE_POINT \| FILE_OPEN_NO_RECALL`) on a directory vs a file | Both open (`0x00000000`); handle type check reports `isDir=True` on the directory and `isDir=False` on the file |
| `NtCreateFile` with `FILE_NON_DIRECTORY_FILE \| FILE_OPEN_REPARSE_POINT \| FILE_OPEN_NO_RECALL` on a file vs a directory | File opens (`0x00000000`); directory fails with `0xC00000BA` (`STATUS_FILE_IS_A_DIRECTORY`) |
| B1 retest: empty `cache\d1` moved to `docs\saved`, `ChangeTime` restored, junction `cache\d1 -> docs\saved`, literal steps 3–4 | Step 4 opens the junction itself (`0x00000000`, `idMatchesScan=False`, `isReparse=True`); skipped, `docs\saved` intact |
| B2 retest (clean nested group `grp\sub\data.json`): pin parents as in step 3, files with `FILE_WRITE_DATA \| DELETE`, release own pin on each dir before `DELETE` share=0 | All opens succeed (`0x00000000`); `CreationTime`, `LastWriteTime` and `ChangeTime` stay unchanged |
| B2 retest (active ties in `grp\sub`): running `.exe` (CWD elsewhere), `LoadLibraryW`-loaded `.dll`, and CWD-only process | All three fail with `0xC0000043` (`STATUS_SHARING_VIOLATION`) -> group skipped |

## Closure of review 0014

| ID | Status | Evidence in `1ff23b8` |
| --- | --- | --- |
| B1 | Closed | `safety.md:68` mandates relative `NtCreateFile` with `FILE_OPEN_REPARSE_POINT \| FILE_OPEN_NO_RECALL` (plus `FILE_NON_DIRECTORY_FILE` for files) for every open in Run; step 3 (`safety.md:74`) checks ancestor directory type, reparse and cloud attributes; S05/S09 and `t0026` updated. |
| B2 | Closed | `safety.md:72` tests files with `FILE_WRITE_DATA \| DELETE` and directories with `DELETE` (no sharing), children first, releasing our own pin; read-only closed-handle view recorded in `safety.md:99` (`Accepted risks`) and `architecture.md:105-106`; S18 and `t0027` updated. |
| B3 | Closed | `safety.md:37,54,65` pins one clock sample at scan start for all ages (including Run re-checks), re-checks at scan end, measures 15-minute expiry by `GetTickCount64`, and checks against scan start in Run; S21 and `t0028` updated. |
| B4.1 | Closed | `safety.md:46-47` defines overlap against Temp groups, category folders and matching thumbnails whether or not the path exists, adds ignoring-case to bullet 3, and treats any `.` or `..` component as skipping Temp; S19 updated. |
| B4.2 | Closed | `safety.md:28` adds ignoring-case and final-path comparison on fixed drives for personal and sync folders; S03 and `t0029` updated. |
| B4.3 | Closed | `safety.md:36` skips read-only files and directories; S18 and `architecture.md:107` updated. |
| I1 | Closed | `safety.md:35` lists `OFFLINE`, `RECALL_ON_OPEN`, `RECALL_ON_DATA_ACCESS`, `PINNED` and `UNPINNED`; S05 updated. |
| I2 | Closed | `safety.md:90` saves both before and after existence/type/bytes with a checksum in its own file checked like the journal before every use. |

## Pin release, skill and architecture check

- **Run step 1 pin release (`safety.md:72`):** Releasing our own pin on a directory before its `DELETE` share=0 check keeps its parent pinned, opens with `FILE_OPEN_REPARSE_POINT | FILE_OPEN_NO_RECALL`, performs no disposition, and relies on steps 3–4 to re-pin and verify 128-bit ID and attributes before any deletion. No hole introduced.
- **Skill and architecture:** `.claude/skills/safe-deletion/SKILL.md` and `docs/architecture.md` match `docs/safety.md` with no contradiction.

## Notes (not blocking)

- On a `DELETE`-only `NtCreateFile` handle (`0x00010000`, without `FILE_READ_ATTRIBUTES`), `GetFileInformationByHandleEx(FileStandardInfo)` succeeds (`isDir=True`) while `FileBasicInfo` fails with error 5 (unlike `CreateFileW`, which adds `FILE_READ_ATTRIBUTES` implicitly). Steps 3 and 4 already request `FILE_READ_ATTRIBUTES`; for step 1's directory check, use `FileStandardInfo` or include `FILE_READ_ATTRIBUTES`.
- `.claude/skills/safe-deletion/SKILL.md:14` summarizes step 1 as *"with write and delete access"* while `safety.md:72` specifies `FILE_WRITE_DATA | DELETE` for files and `DELETE` for directories; acceptable because the skill defers to `safety.md`.

## Commands

- `just check-all`: exit 0 (`blood check`, `blood lint`, `blood test` 3/3 passed, `test_integrate.py` 11/11 OK).
- TempDir NTFS probes (`NtCreateFile`, `FSCTL_SET_REPARSE_POINT`, `SetFileInformationByHandle`, `GetFileInformationByHandleEx`, `LoadLibraryW`, running `.exe` copy): all passed as recorded above.

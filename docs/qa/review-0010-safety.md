# Review 0010: Windows safety contract, second pass

Verdict: FAIL
Reviewed-Commit: d7e247b4642dc57fa074f5fa5f9a12273bde54bb

No path to deleting a file outside the allowlist was found. The contract fails for the opposite reason: on a default Windows install, rules B1 to B4 switch off whole categories or all cleaning, and B5 is a required message the interface cannot carry. Probes wrote only in new temporary folders. System folders, ACLs and the registry were only read. Nothing was cleaned or elevated.

## F1 to F9

| Finding | State | Evidence in the text |
| --- | --- | --- |
| F1 parent escape | Closed | `safety.md:128-132` names access and sharing. Reproduced below |
| F2 personal files in `Windows.old` | Closed for data loss | `safety.md:56-63`, S17. The new check never passes: B3 |
| F3 "not open" is not "not in use" | Closed | `safety.md:148-161`, S18 to S20. Consequences: B4, I1, I3 |
| F4 clock | Closed | `safety.md:162-167`, S21. One more residual: I2 |
| F5 protected helper | **Open** | The check exists but rejects every default installation: B1 |
| F6 `isolated` | **Open** | Owners and rights are defined, the last condition cannot be established: B2 |
| F7 empty directory | Closed | `safety.md:141-142`. Probe: directory error 38, empty file returns `::$DATA` |
| F8 choice within Main | Closed | `Rules` in `architecture.md:49-56`. Snippet compiles |
| F9 closed reasons | Closed | `Reason` in `architecture.md:60-63`. Snippet and `skip_busy` compile. The negative case was not rerun |

F1 on NTFS, with the parent held during each operation:

| Access, sharing | Save by rename | Move parent out | Move grandparent |
| --- | --- | --- | --- |
| attributes, R | works | **works** | not tried |
| + list, R | error 32 | error 32 | error 5 |
| + list, RW (the contract) | works | error 32 | error 5 |

`ReplaceFileW` also works under the contract's pin, with an unpinned control.

## Blockers

### B1 `architecture.md:89-92`, `safety.md:176-179`: Advanced is never available

The helper and every ancestor *including the volume root* must deny other principals "add children". The default `C:\` ACL here has `Authenticated Users:(AD)`, and an unelevated request for that right on `C:\` succeeds. So the check always fails, for all eight items.

**Fix.** Keep the full list for the image and its own folder, where a DLL can be planted. For higher ancestors disqualify only rights that can replace or re-permission the chain: delete, delete child, `WRITE_DAC`, `WRITE_OWNER`. **Eval t0013:** the real default `C:\` descriptor passes; delete child for Users on an ancestor fails.

### B2 `safety.md:171-184`: Windows Temp and Prefetch can never be cleaned

- **Windows Temp.** Its purpose is that users add files. An unelevated open of `C:\Windows\Temp` with add-file and add-subdirectory rights succeeds, so this ancestor always fails isolation.
- **Prefetch.** The right is refused there (error 5), but the text also wants evidence of protection "since creation" or that earlier handles are excluded. No API is named. Zero sharing does not supply it: an earlier `WRITE_ATTRIBUTES` or `WRITE_DAC` handle did not stop the exclusive open; only `WRITE_DATA` did (32).

**Fix, needs the Orchestrator because D1 made isolation mandatory.** Recommended: defer Windows Temp from v1. For Prefetch, accept trusted owner and DACL on leaf and chain, plus pins and exclusive open, and record earlier metadata-only handles as a residual. Such a handle cannot redirect a disposition made by verified handle. **Eval t0014:** default descriptors for both folders, with the chosen result.

### B3 `safety.md:58-62`: Previous Windows is always refused

"Any file" and any "link" in a personal folder block the item. Windows itself puts both there. On this machine every personal folder checked in the live profile holds `desktop.ini`, and Documents holds three links in the live, `Public` and `Default` profiles. `C:\Users` also has the links `All Users` and `Default User`. There is no `Windows.old` here, so this is inferred from live profiles. A user who has moved every document out would still be refused, with a message pointing at a hidden system file.

**Fix.** Ignore a closed list: a regular `desktop.ini`, and the standard compatibility junctions by exact name and expected target, never followed. Say how `All Users`, `Default User`, `Public` and `Default` are treated. Say also who does the first check: unelevated, another user's profile is unreadable, so a PC with two accounts is refused before UAC. **Eval t0015:** a freshly created profile passes; one document or an unknown link refuses. The "empty" control of t0004 hides this problem.

### B4 `safety.md:153-157`: one ordinary registry entry stops all cleaning

"Malformed or ambiguous data stops all cleanup", but the format is not defined. This machine's list holds one pair, and its source starts with `*1\??\`, not `\??\`. A strict parser stops Main until that entry is gone. Stale entries whose file no longer exists have no identity to match and raise the same question.

**Fix.** Define the accepted grammar, including `\??\`, `!\??\` and the observed `*1\??\`. If a path is parsed but absent, compare by components only. An entry that cannot be parsed should stop only if it could overlap a target. Decide whether `PendingFileRenameOperations2` is read; it is absent here and I found no Microsoft documentation for it. **Eval t0016:** these prefixes, a stale entry, an odd pair count.

### B5 `architecture.md:58-63`: the preview cannot say why something is missing

`safety.md:61` requires reporting where personal files were found or what could not be checked. `Preview` has only `ticket`, `rows` and `can_clean`; `Reason` exists only after `clean`, which cannot run in this case. Likewise, a cache skipped because its program runs simply vanishes from the preview.

**Fix.** Add skipped entries to `Preview`, with category, optional path and `Reason`. **Eval t0017:** scan with an active owner and with a personal file; both reasons and the path are visible.

## Sentences two people could implement differently

The first six change what gets deleted or whether cleaning works. Settle them with the blockers.

| Text | Readings |
| --- | --- |
| "Never fold case" (`safety:110`) | `GetSystemWindowsDirectoryW` returns `C:\WINDOWS`; the folder on disk is `Windows`. Exact comparison rejects every system root. Or resolve the root by identity, then use its enumerated name |
| "recency" of a subtree (`safety:149`) | Files only, or directories too. Of 7,357 first-level Temp folders here, 7,252 have no recent file but only 213 also have no recent directory (creation and write times) |
| "contention" (`safety:149`) | Files only, or directories too. See I1. Also unstated: how to test it without a zero-share open that disturbs other programs during a scan |
| "Skip the group on any failure" (`safety:150`) | Does a sibling link, hard link or extra stream skip its group, or only itself? |
| "Stop on journal failure" (`safety:203`) | A crash can leave a torn last record. Either it is reported as a gap and a new journal starts, or cleaning is blocked for good |
| "Reopen from the root" (`safety:128`) | Volume root or allowlisted root. Only the volume root pins `AppData` and the profile |
| "A failed shared check stops the run" (`safety:6`) | "Shared" is undefined. If Roaming cannot be resolved, does a Temp-only run stop? |
| "before deletion" (`safety:158`), "again before mutation" (`safety:154`) | Per row, group or run. The clock check does say "each mutation" |
| "Check all instances" (`safety:159`) | By image name, full path or profile in use. Owners of shader and thumbnail caches are not named; "Explorer" would disable thumbnails for good |
| "sync roots" (`safety:106`) | No source given: OneDrive settings, registered sync roots or attributes |
| First-level rule for `AdminTemp` (S18) | "Temp" may or may not include Windows Temp |
| "expiry", "group" (`safety:125,200`) | No duration and no maximum size |
| "Show selected paths" (`safety:123`) | All rows, or a summary with a list |
| Empty directories (`safety:139`) | `Kind`, and whether they need seven days in Temp |
| "match the request" (`architecture:96`) | The helper receives only an ID and a ticket and has nothing to compare it with. A well-formed forged ticket cannot be detected, yet S15 tests one. State that local confirmation is the control |
| "Require the same user" (`architecture:97`) | Where the helper learns the caller's identity. A standard user who enters an administrator's password becomes another user, so Advanced is unavailable to them; say so |
| Result of the helper | No return channel is defined |
| "trusted release manifest" (`architecture:120`) | Where it lives and what makes it trusted |
| "system dialog" (`architecture:102`) | Which one, and how it shows a long list, given the ban on UI DLLs |

## Improvements, not blocking

- **I1. A program whose only tie to a Temp folder is its working directory.** With such a process running, `data.json` opened exclusively and was deleted under the contract's pin. An exclusive open of the directory failed with 32, so testing directories too detects it. **Eval:** extend t0005.
- **I2. A clock that was behind when the file was written.** After a dead firmware battery, a file saved with a 2015 date looks years old once the clock is corrected. All its times are wrong, so S21 cannot see it. List it beside the residual at `safety.md:166`. **Eval:** extend t0008.
- **I3. Programs that stay in the background.** Edge had 11 processes and Discord one, none with a main window. Their caches would be skipped every time until the user really quits them. Keep the rule, but name the program to close (needs B5).
- **I4. A full disk.** Intents must be flushed first, so with no free space the journal can fail exactly when cleaning is needed. Reserve its space in advance. Reasoned, not reproduced.
- **I5. Two instances.** The exclusive journal stops the second one safely. Say that it reports "already running", and does not report the first one's open intents as a crash.
- **I6. Main refuses to run elevated.** With UAC disabled, or in the built-in Administrator account, nothing works. Show that reason.
- **I7. Recycle Bin.** Emptying the user's own bin is routed through the helper, so it is lost wherever the helper is missing. Consider an unelevated route; it changes `allow` and the Lean model.

## What held

- **Links and placeholders.** Checks before open and on the handle, no descent and no recall. No gap found on paper.
- **Profile elsewhere.** Another fixed NTFS volume works. Network, ReFS and redirected profiles are skipped. Both known-folder queries agree here.
- **Crash.** Unresolved intents become unknown and are never replayed.
- **Changes between scan and clean.** Identity, size and times are compared again under the pin. A second cleaner only causes skips.
- **Clock.** A step between scan and clean stops the run, at worst requiring a new scan.

## Commands and limits

`just check-all`: exit code 0. Both contract snippets, added to an export of the commit: `blood check` passed. NTFS probes: C# from PowerShell calling `CreateFileW`, `MoveFileExW`, `ReplaceFileW`, `GetFileInformationByHandleEx` and `SetFileInformationByHandle`. The probes opened by path, not with `NtCreateFile`. Environment: Windows build 26100 x64, NTFS, not elevated, Blood 0.0.23.

Not verified: the full ACLs of Windows Temp and Prefetch (unreadable without elevation), a real `Windows.old`, handler scope, UAC behavior and cloud placeholders.

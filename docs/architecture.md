# Architecture

Target `app → platform → core`. The [app](../app/main.blood) currently uses
`core.product()` directly. These [contract](safety.md) interfaces compiled
in an isolated workspace with a stub Windows implementation.

## Decision core

`core` has `caps: []`. These total functions are the Lean model boundary.

```blood
namespace core

@derive(Copy, Eq) pub enum Kind { Temp, Cache, AdminTemp, AdminFile, Managed }
@derive(Copy, Eq) pub enum Age { Invalid, Recent, Week, Unused }
@derive(Copy) pub struct Facts {
    kind: Kind, age: Age, advanced: bool, elevated: bool,
    checked: bool, unchanged: bool, confirmed: bool, isolated: bool
}
pub fn eligible(k: Kind, age: Age) -> bool {
    match k {
        .Temp | .AdminTemp => age is .Week,
        .Cache | .AdminFile => age is .Week || age is .Recent,
        .Managed => age is .Unused,
    }
}
pub fn allow(f: Facts) -> bool {
    let admin = !(f.kind is .Temp || f.kind is .Cache)
    eligible(f.kind, f.age) && f.checked && f.unchanged && f.confirmed
        && f.advanced == admin && f.elevated == admin
        && (!admin || f.kind is .Managed || f.isolated)
}
```

Platform maps verified facts, never caller flags. Unknown categories fail
before conversion. `Temp` and `Cache` cover Main. `AdminTemp` covers Windows
Temp, `AdminFile` covers Prefetch and `Managed` covers the other Advanced items.
`Week` means at least 604800 seconds, `Recent` means 0–604799. `Unused` applies
only to Windows-managed actions. `checked` includes all applicable platform
checks (including S17–S21), `unchanged` compares the snapshot, `confirmed` validates the ticket
and `isolated` excludes lower-rights races. Scan uses `eligible`. Each cleanup
mutation requires `allow`. Proving the function leaves the Windows premises to test.

## Platform and UI

```blood
namespace platform

@derive(Copy, Eq) pub struct Rules {
    temp: bool, browser: bool, app: bool, shader: bool, thumbnails: bool,
    nuget: bool = false
}
@derive(Copy, Eq) pub enum Advanced {
    Previous, Updates, Delivery, Prefetch, Bin, Dumps, Minidumps, WindowsTemp
}
@derive(Copy, Eq) pub enum Choice { Main { rules: Rules }, One { item: Advanced } }
@derive(Copy, Eq) pub struct Ticket { priv hi: u64, priv lo: u64 }
pub struct Row { path: str, category: str, bytes: u64 }
pub struct Preview { ticket: Ticket, rows: Vec<Row>, can_clean: bool }
@derive(Copy, Eq) pub enum Reason {
    Unsafe, Busy, Recent, Pending, Active, Changed, Clock, Personal, Denied, Io
}
pub enum Outcome { Requested, Skipped { reason: Reason }, Unknown, Unattempted }
pub service Cleaner {
    fn scan(choice: Choice) -> Preview fails { std.sys.IoError }
    fn cancel()
    fn clean(t: Ticket) -> Vec<Outcome> fails { std.sys.IoError }
    fn elevated(item: Advanced, t: Ticket) -> Preview fails { std.sys.IoError }
}
```

`platform` owns snapshots, tickets, handles, the journal and all Win32 calls.
`scan` replaces the live preview even on failure. Reject an empty Main set.
Any toggle rescans and binds the new set to a fresh ticket. `clean` takes no paths.
Reject invalid tickets or `can_clean = false` before work. Once started,
return one outcome per row in order. App renders localized reasons, including
the affected path from the row. Keep diagnostic details out of the reason enum.

`app` draws the selection and sends its ticket only on confirmation. Cancel
on dismissal. The compiled handler was `fn on(mut s: State, move msg: Msg) needs { platform.Cleaner }`.
In `main`, `provide { ui.WindowHost, platform.Win, platform.Windows }` and use
an inline closure for `ui.app.run`. `Windows` implements `Cleaner` using private
operations on the `Win` extern service.

## Advanced boundary

1. Main stays unelevated. An administrator installs a separate minimal helper
   at a fixed path under Program Files. **Before offering Advanced and before
   UAC**, verify the expected image and pin its non-reparse path. Require
   [trusted ownership and permissions](safety.md#isolation) on the image
   and every ancestor including the volume root. No non-admin writes.
   Missing, portable, writable or unverifiable means Advanced unavailable.
   Only confirmation of `One` requests UAC. Accept exactly an `Advanced` ID
   and fixed-width ticket. Reject extra or malformed input. No paths, patterns,
   commands, inherited handles or user-supplied configuration.
2. Use the launch ticket only to match the request. It cannot authorize a
   privileged write. Require the same user/session and an elevated interactive
   token. Require [trusted DLL paths](https://learn.microsoft.com/en-us/windows/win32/dlls/dynamic-link-library-security)
   and allowlisted machine registrations. Ignore caller environment, working
   directory and per-user COM overrides. Reject an elevated Main launch.
3. `elevated` independently resolves, scans and checks that one item. Use a
   system dialog loaded from System32 after startup for the authoritative
   preview and loss warning. Require
   explicit confirmation of a new local ticket. UAC consent alone is insufficient.
   Revalidate, execute once, journal and exit. No persistent broker.
4. For a Windows-managed action the preview unit is one category on one verified
   volume for one user. Show the entire scope, handler and estimate, including
   count for the bin. Requery before execution. Any change requires a new preview.
   [GetSpaceUsed](https://learn.microsoft.com/en-us/windows/win32/api/emptyvc/nf-emptyvc-iemptyvolumecache-getspaceused)
   and [Purge](https://learn.microsoft.com/en-us/windows/win32/api/emptyvc/nf-emptyvc-iemptyvolumecache-purge)
   expose amounts. Equal totals cannot establish file identity. Disclose that
   Windows selects the contents at execution. Never substitute an aggregate
   for a file-level engine preview.

**Build gate (S15).** Inspect the helper's normal and delay imports with
`llvm-readobj --coff-imports`. No `pkg/ui`, UI/graphics DLLs or dynamic CRT.
Permit only audited system dependencies with protected resolution before
entry. Verify transitive dependencies too. A check inside `main` comes
[too late](https://learn.microsoft.com/en-us/windows/win32/dlls/dynamic-link-library-search-order).
Check the installed image against the trusted release manifest before launch.

## Handler evidence

Read-only inspection on build 26100 of `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches`
and machine `CLSID\…\InprocServer32` found these [registrations](https://learn.microsoft.com/en-us/windows/win32/lwef/disk-cleanup).
No handler or cleanup command ran. Use only the named in-process
`IEmptyVolumeCache` handler on one explicit volume. Never run `cleanmgr` or
write `StateFlags*`. Reject unknown registrations, arguments or scope changes.

| Registered category | Server |
| --- | --- |
| Previous Installations | `setupcln.dll` |
| Update Cleanup | `scavengeui.dll` |
| Delivery Optimization Files | `domgmt.dll` |
| Recycle Bin | `shell32.dll` |
| System error memory dump files | `dataclen.dll`, `0x23C`, every top-level `%WINDIR%\*.dmp` |
| System error minidump files | `dataclen.dll`, `0x27D`, recursive `%WINDIR%\Minidump\*.dmp` including matching directories and their contents |

**Deferred beyond v1.** `Windows Error Reporting Files` recursively covers
`%ALLUSERSPROFILE%\Microsoft\Windows\WER` including ReportQueue (`*.*`, `0x7D`)
and registers `wermgr.exe -purgestores`. Its reach needs a VM test.

No dedicated Prefetch or Windows Temp key was present. `Temporary Files`
also targets logs and user Temp. Exclude that mixed handler. Validate exact
scope in a disposable VM before enabling any handler. `Previous Installations`
has no registered folder list. Its exact scope is unverified.

## Blood 0.0.23

- `blood guide ffi` verified `extern service`, exact `Ffi.symbols`,
  `windows: Link { c_sources: [...], libs: [...] }` and `Dep.allow_ffi`.
  Grant only the required capabilities. Keep Windows ABI details in platform.
- `blood map --sig 'std.sys.Fs.*'` plus `blood show --sig std.sys.Fs`
  found `lstat`, `stat_fd` and path-based `remove`. `Stat.file_id()` is
  optional. `nlink` can be zero and `changed` can fall back to creation time.
  `win_is_symlink_or_junction` excludes cloud placeholders.
- `blood map --sig 'std.os.*'` found `DirFd.open_dir_at_nofollow`,
  `DirFd.unlink_at` and `with_win32_handle`. The callback borrows a pinned
  handle. Unlink still takes a name. None of these supplies the whole
  access, sharing, stream and same-handle disposition contract.

## Native evidence

2026-12-26, Windows build 26100 x64, unelevated, fixed NTFS, Blood `#5451f8f8`.
Scratch `blood check` and `blood build app.main -o probe.exe` passed with
`pkg/ui`. Initial `blood test --engine native --show-output` passed 5/5
(two prototype smoke tests and three NTFS probes). The revised interfaces
above compiled again. Both revised tests passed, covering the stub service
and a separate truth table for all 1,280 inputs to `allow` (11 allowed).
This checks the finite decision, independently of the pending Lean proof.

The three NTFS probes used `std.r#test.TempDir.new_in` under `target/` with a C fixture linked
to `kernel32` and `ntdll`. Both sides of the junction were inside that TempDir.

| Probe | Observed result |
| --- | --- |
| Save `dir\x` ID, rename `dir`, replace it with a junction to `other` containing its own `x`. | `Fs.lstat(dir)` reported `Symlink`. `Fs.open` with `.ReadNonBlockNoFollow` on `dir\x` succeeded. `stat_fd` matched `other\x` and differed from the saved ID. Both sentinels survived. |
| Hold a reader sharing read only. Request `DELETE` with no sharing. Close reader and test `FileDispositionInfo` on a read-only fixture, then on a normal control. | Open failed with 32 (sharing violation). Read-only open succeeded but disposition failed with 5 (access denied). Bytes survived. Normal disposition and close removed the control. |
| Hold parent sharing read only, try rename, open `x` relative to parent via `NtCreateFile` with `DELETE` and share zero. Create `x:extra` with all share flags. | Rename failed with 32. Stream creation succeeded. `FileStreamInfo` went from one stream to two. An earlier unaligned buffer failed with 998. Explicit 8-byte alignment fixed the query. |

Review 0003 reproduction on the same build, in fresh NTFS temporary directories.
With the parent held, try a sibling save by replacement rename and move the
parent out of Temp. With attributes alone the moved child still matched ID,
basic and standard information. Relative open and disposition removed it in
the simulated Documents tree. An empty directory returned 38 for `FileStreamInfo`.

| Parent access | Sharing | Parent move | Sibling save |
| --- | --- | --- | --- |
| Read attributes | Read | Succeeded | Succeeded |
| Also list directory | Read | Blocked (32) | Blocked (32) |
| Also list directory | Read and write | Blocked (32) | Succeeded |

Recompiled the review 0003 snippets. The new Temp-only selection test and
the unchanged decision table passed. The [architecture eval](../regressions/review-0003.md)
failed on the original string reason and passed with `Reason`. Passing a string
now fails `type_mismatch`. [S01–S21](safety.md#required-evidence) still need
executable implementation tests before enabling the corresponding features.

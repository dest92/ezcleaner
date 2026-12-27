# Architecture

Dependencies go one way: `app -> platform -> core`. The rules are in [safety.md](safety.md). v1 has no elevated code; [advanced.md](advanced.md) is not approved.

## Decision core

`core` has `caps: []`. These total functions are the boundary of the Lean model. They stay as they are even though v1 uses only part of them.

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

In v1, `kind` is `Temp` for the Temp category and `Cache` for the rest, also for empty directories. `advanced` and `isolated` are always false, and `elevated` is the real token state, so `allow` refuses an elevated run too. `checked` means every rule of the contract passed, `unchanged` that the object equals the scan, `confirmed` that its ticket was consumed. The scan uses `eligible`; every deletion requires `allow`. Proving the function does not prove what Windows reports.

The age uses the newest of creation, write and change time, as the Lean engine model does.

## Interface

`core` holds the shared words. `platform` owns snapshots, tickets, handles, the journal and every Win32 call.

```blood
namespace core

@derive(Copy, Eq) pub enum Category { Temp, Browser, App, Shader, Thumbnails, Nuget }
@derive(Copy, Eq) pub enum Owner { Chrome, Edge, Discord, Nuget, Dotnet, MsBuild, VisualStudio }
@derive(Copy, Eq) pub enum Reason {
    Unsafe, Busy, Recent, Pending, Active, Changed, Clock, Personal, Denied, Io
}
```

```blood
namespace platform

@derive(Copy, Eq) pub struct Ticket { priv hi: u64, priv lo: u64 }
pub struct Row { category: core.Category, path: str, bytes: u64 }
pub struct Skip {
    category: core.Category, path: Option<str>, reason: core.Reason, close: Option<core.Owner>
}
pub struct Preview { ticket: Option<Ticket>, rows: Vec<Row>, skipped: Vec<Skip>, past: Past, unplaced: Vec<Unplaced> }
pub enum Unplaced { At { path: str }, SyncRoots, KnownFolder }
pub struct Past { unknown: u64, gap: bool }
pub enum Outcome { Removed, Requested, Skipped { reason: core.Reason }, Unknown, Unattempted }
@derive(Copy, Eq) pub enum Stop { Elevated, Running, Journal, Clock, Ticket }
pub struct Done { outcomes: Vec<Outcome>, stopped: Option<Stop>, unplaced: Vec<Unplaced> }
pub service Cleaner {
    fn scan(categories: [core.Category], watch: Progress -> bool) -> Preview fails { Stop }
    fn cancel()
    fn clean(t: Ticket, go: u64 -> bool) -> Done fails { Stop }
    fn damaged() -> Reset fails { Stop }
    fn reset(r: Reset) fails { Stop }
}
```

- One call at a time: `scan`, `clean`, `damaged` and `reset` fail with `Running` while another works, also from `watch` or `go`, and change nothing.
- `scan` replaces the live preview, even when it fails. A repeated category counts once. It gives no ticket when there are no rows. `past` has the rows a crash left unresolved and whether a write was cut or a page damaged. `watch` answers false to cancel.
- `close` is set exactly when `reason` is `Active` and the program is known. With several owners, it names the first one found running.
- `clean` takes no path. It fails only before the first deletion, with `Ticket` for one that is not live. Later stops go in `stopped`, with one outcome per row in order.
- `Removed` means the object was seen to be gone after its deletion. `Requested` means Windows accepted the deletion, but the object is still there, as when another program has it open, or could not be looked at.
- `cancel` voids the ticket, and a scan in progress gives none. During a run, `go` is told how many rows are finished, before each batch and each row. When it answers false, that takes effect after the current row, and the rest are `Unattempted`.
- `rows` is the only place with whole paths. The evidence behind the ticket keeps each name and its folders once.
- `damaged` gives the one-use `Reset` for a damaged journal. It fails with `Ticket` for a sound one, and with the reason when the journal could not be judged. A `Reset` cannot clean.
- `app` turns enums into text, sends the ticket only on confirmation and cancels on dismissal.
- `app` calls `Cleaner` from one worker thread, in `app/worker.blood`. The window gives it one order at a time and looks at its progress only while it works. Closing the window ends the work after its current step.
- A ticket covers every row of its scan. So the first scan reads all categories and its ticket is voided at once; asking to clean scans exactly the ticked ones, and the confirmation shows the rows of that ticket.
- The same thread reads and changes the settings, through `Tuner` in `app/tuner.blood`: their file is another `Store` than the journal, and when it cannot be opened only their tab stops. `recover` runs once, before the first order. The tab reads the states each time it opens; whether a build is locked comes from `Registry.unlocked`, and emptying a refused file is offered only when `SettingsReset.damaged` answers.
- `LOCKED` in `app/main.blood` makes the window say that this build deletes nothing. It changes together with the `Fence` that `main` provides; a test compares both.

| `Reason` | Used for |
| --- | --- |
| `Unsafe` | Name, link, cloud entry, stream, hard link or unverified root |
| `Busy`, `Denied`, `Io` | Sharing violation; access denied or read-only; any other error |
| `Recent`, `Clock` | Under seven days; missing or future file time |
| `Pending`, `Active` | Pending restart; running owner or unreadable process list |
| `Changed`, `Personal` | Differs from the scan; touches, or may touch, a personal or sync folder |

Deletion has one lock and one call, both in `platform/delete.blood`. While `RELEASED` is false, nothing is even opened for deletion unless a directory held open above it is the `Yard` this process created. Every `extern service` is private to `platform`: another package can provide them all with `platform.Native`, or with `platform.Windows`, but the compiler lets it call none.

A disqualified Temp group is one `Skip` with the group's path and the first reason found.

## Blood 0.0.23

- `blood guide ffi` covers `extern service`, exact `Ffi.symbols`, `windows: Link { ... }` and `Dep.allow_ffi`. Grant only what is needed.
- `std.sys.Fs` deletes by path. `nlink` can be zero, `changed` can fall back to creation time, and `win_is_symlink_or_junction` leaves out cloud placeholders.
- `std.os.DirFd` opens children relative to a handle, but `unlink_at` still takes a name. Nothing in `std` gives the access, sharing, stream and same-handle deletion the contract needs, so `platform` calls Win32.

## Native evidence

Windows build 26100 x64, fixed NTFS, unelevated, 2026-12-26. Every change was made in new temporary folders; system state was only read.

| Probe | Result |
| --- | --- |
| Parent held for attributes only, read shared | It can be moved out of Temp; the child still matches and was deleted in its new place |
| Same plus list access, read shared | Move fails with 32, but so does another program's save by rename |
| Same plus list access, read and write shared (the contract) | Move fails with 32; saves by rename and by `ReplaceFileW` work |
| Whole contract order: pins from `C:\` down, relative opens, exclusive target, disposition | A file and an empty directory were removed; their sibling stayed |
| Exclusive open of a directory we pinned | Fails with a sharing violation, so contention is tested first |
| Process with only its working directory in a folder | Its files can be deleted; an exclusive open of the folder fails with 32 |
| Target held by a reader | Exclusive open fails with 32 |
| Running program or loaded DLL, no handle open | Exclusive open succeeds for `DELETE`, fails for `FILE_WRITE_DATA \| DELETE`; unused files keep their three times |
| Read-only view, handle closed | Both opens succeed; disposition fails with 5: an accepted risk for its group |
| Read-only file or empty directory | Opens, but disposition fails with 5 |
| New stream while the file is open without sharing | Succeeds: an accepted risk |
| Empty directory moved out, times restored, junction in its place | Without `FILE_OPEN_REPARSE_POINT` every check matches and the outside directory is deleted. With it the junction itself opens and is skipped |
| `NtCreateFile` flags | `FILE_DIRECTORY_FILE` with `FILE_OPEN_NO_RECALL` always fails with `0xC000000D`; `FILE_NON_DIRECTORY_FILE` works with both flags |
| Empty directory held open, then turned into a junction in place | It works, even with no sharing for writing. A create by path lands on the far side; one relative to the held handle fails with `0xC0000280` and creates nothing |
| `FileStreamInfo` | 38 on a directory without streams, `::$DATA` on an empty file, 998 when the buffer is not 8-byte aligned |
| Old file or folder moved on the same volume | Creation and write times stay old; change time becomes the time of the move |
| Names | `GetSystemWindowsDirectoryW` gives `C:\WINDOWS`, the listing `Windows` |
| Pending restart list | One pair, whose source starts with `*1\??\` |
| 7,357 Temp groups | 7,252 have no recent file; 213 also have no recent directory (creation and write time only). Changing the ACL of `L\Temp` renews the change time of everything below |

These are probes, not tests. The [ordered tests](safety.md#tests-before-the-engine-may-delete-outside-a-tempdir) are still to be written.

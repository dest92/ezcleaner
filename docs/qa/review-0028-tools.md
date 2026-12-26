Verdict: FAIL
Reviewed-Commit: 84667a565a74f9493a39bd854439477ea4dfb4fb

# Review 0028: simplified tools

Scope: `chore/gates` at `84667a565a74f9493a39bd854439477ea4dfb4fb`, reviewing the change
from review 0024. The design reviewed is the one in `F:/Trabajo/ezcleaner/.worktrees/_briefs/tools-4.md`:
manifest capabilities replace process-name lists; exact FFI symbols and one named platform
file replace the old gateway lists. Scratch work was under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-5/`; no real cleanup, network access,
process launch, or window was performed.

## Findings

### F1 (High) - `std.os.Libc` bypasses the capability gate and the Fs mutation ban

The manifest gate in `tools/gates.blood:128-155,174-196` checks `caps` for `core`, `platform`,
`app`, `tools` and `regressions`, but `std.os.Libc` is a separate stdlib extern service and is
not in the capability table or `ffi.symbols` gate. The gateway's Fs ban
(`tools/gateway.blood:21-39`) lists owners `Fs`, `OpenHow`, `sys`, `fs_ops`, `TempFile` and
`Libc`; it does not recognize the public `std.os.*` wrappers whose owner is `os`. The compiler
accepts `provide { std.os.Libc }` at a product root even with `caps: []`.

Scratch reproduction on `chore/gates`:

- `platform/os_probe.blood` (added to `platform`, no change to `platform/package.blood`):
  ```blood
  namespace platform

  pub fn bad(path: str) needs { std.os.Libc } fails { std.os.Errno } {
      std.os.unlink(path)?
  }

  pub fn net(addr: u32, port: u16) needs { std.os.Libc } fails { std.os.Errno } {
      let fd = std.os.tcp_connect(addr, port, std.Option.None)?
      std.os.close(move fd)?
  }
  ```
- `app/main.blood` calls `provide { std.os.Libc } { platform.bad(...); platform.net(...) }`
  in the production entry point. `app/package.blood` remains `caps: []`.
- `blood check` exit 0 (`ok: check`); `blood build app -o target/probe-net.exe` exit 0;
  `ezt check all` exit 0 with all ten gates OK (`file-size`, `line-endings`, `spec-names`,
  `just-recipes`, `toolchain`, `architecture`, `deletion-gateway`, `features`, `regressions`,
  `links`).

This is a production deletion path outside the permitted place (any absolute path passed to
`std.os.unlink`) and also a network path (`std.os.tcp_connect`) from a package with `caps: []`.
The executable was built but not run. The same route covers `std.os.rename`, `std.os.write_all`,
`std.os.mkdir`, `std.os.rmdir`, `std.os.link`, `std.os.symlink`, `std.os.chmod`, and other
`std.os.Libc` wrappers; direct `Libc.open`/`Libc.write`/`Libc.socket` methods are not in the
gateway's `Libc` method ban either (only `unlink*` and `rename*` are there at
`tools/gateway.blood:37`).

### F2 (High) - C `c_sources` plus unreviewed `libs` bypasses the FFI table

`check_ffi_symbols` (`tools/gateway.blood:115-132`) checks only `ffi.symbols` entries; it does
not inspect `ffi.windows.libs`, and `check_c_file` (`:134-148`) only blocks a token list of
C/Win32 names. A C source can call an unreviewed Win32 API by direct name, and the package can
add its library without any manifest refusal.

Scratch reproduction: `app/package.blood` with `caps: []` and

```blood
ffi: Ffi {
    symbols: ["ez_*"]
    windows: Link { c_sources: ["evil.c"], libs: ["winhttp"], ld_flags: ["-Wl,/SUBSYSTEM:WINDOWS"] }
}
```

`app/evil.c` defines `int ez_net(void)` calling `WinHttpOpen` and `WinHttpCloseHandle`; `app/net.blood`
declares `extern service Net { fn open() -> i32 = "ez_net"; }`; `app/main.blood` calls it through
`provide { Net }`. `blood check` exit 0; `ezt check all` exit 0 (all ten gates OK). The probe was
not built or run, so no network request was made; the accepted source and manifest are enough
to reach WinHTTP through an unreviewed library. A production C source can equivalently call any
Win32 API absent from the token denylist (for example WinHTTP or WinINet) using `ez_*` exported
symbols.

### F3 (Medium) - A `*_tests.blood` file with a literal real path is only a note

`tools/gateway.blood:160,178` treats every `_tests.blood` mutation as a note without checking
whether the path is a TempDir. The brief requires tests to be judged by "deletes only below a
TempDir" where that can be seen, with notes only when it cannot be seen.

Scratch reproduction: add `platform/evil_tests.blood` to `platform`:

```blood
namespace platform

test "evil" {
    provide { std.sys.Host } {
        std.sys.Fs.remove("C:\\Windows\\win.ini")?
    }
}
```

`ezt check deletion-gateway` exit 0 and prints only
`platform/evil_tests.blood:5: note: 'Fs.remove' in test file (verify TempDir scope).`
`blood check` exit 0. The test is part of the `platform` package and is executed by `blood test`
(which `just check-all` runs); no test was run during this review. The literal path is visible
to the gate, so this is a false negative, not an uncertain TempDir case.

### F4 (Medium) - The closed engine-delete row comment does not describe how to open it

`tools/gateway.blood:7-9` claims the engine native-delete row is ready and says:

> To open, add the exact symbol name to this list and its single owning file to `allow_fs`.

That is false in the current code. `allow_fs` is a local boolean for exactly
`platform/platform.blood` (`tools/gateway.blood:158`), used only to exempt all `Fs` mutation
methods in that file. Native symbol allowance is separate: `is_danger_symbol` receives
`allow_win_ro = p == "platform/win.blood"` (`:159,165,169`). Adding a new symbol to
`platform_ffi_symbols` allows the manifest declaration and `platform/win.blood` only; it does
not allow the symbol in a new file. Adding a file to `allow_fs` would not allow its `extern`
symbol and would allow every `Fs` mutation in that file. There is no per-symbol owning-file
row. The latest `feat/engine` copy (`c3b8a9ab6bfa6ffa9ebeee28fe596ef023ee4345`) demonstrates
the gap: `platform/delete.blood` is refused at
`extern symbol 'SetFileInformationByHandle' forbidden here`, and `platform/package.blood`
refuses `ez_hold_at` and `SetFileInformationByHandle` as not in the reviewed table.

### F5 (Note) - False refusals on current branch copies

No false refusal found from the corrected F3 rules. Copies of the live branch commits were
tested with the built `ezt` binary:

- **main** `99fa6ae9b91f9a77aae1a3ccbb6e4e2a3cb3c6fc`: `ezt check all` exit 1.
  `deletion-gateway: OK` (only test notes). Remaining failures: missing gates-branch artifacts
  (`justfile` recipes, `.github/workflows/ci.yml`, `tools/package.blood`, `app/package.blood`
  explicit `caps: []`) because the copy predates merge with `chore/gates`, and
  `regressions/scan_fakes_tests.blood: invalid eval filename` (true naming gap in main; the
  helper has no tests and does not use `<id>_<slug>_tests.blood`). `line-endings` and
  `file-size` are OK.
- **feat/ui** `fe0164bb1cf3ca52b17290479abe044cbb96453c`: `ezt check all` exit 1.
  `deletion-gateway: OK`; `line-endings` and `file-size` are OK (the earlier `hatch.z` CR
  refusal and `app/native.c` local-name `system` refusal are closed). Remaining failures are
  the same missing gates-branch artifacts and `scan_fakes_tests.blood` naming gap. All true
  gaps/integration gaps, not false refusals.
- **feat/engine** `c3b8a9ab6bfa6ffa9ebeee28fe596ef023ee4345`: `ezt check all` exit 1. Remaining
  failures are true gaps/closed rows: `workspace.blood` unexpected member `crash`;
  `app/package.blood` missing explicit caps; `crash/crash.blood:46` `sys.write_text` outside
  `platform/platform.blood`; `platform/delete.blood:14` `SetFileInformationByHandle` forbidden;
  `platform/package.blood` symbols `ez_hold_at`, `SetFileInformationByHandle`, `CreateDirectoryW`,
  `ReadFile`, `WriteFile`, `FlushFileBuffers`, `GetSecurityInfo`, `EqualSid`, `LocalFree` not in
  the reviewed table; `platform/store.blood:13,15` `CreateFileW`/`WriteFile` externs forbidden
  here; `regressions/cleaner_fakes_tests.blood`, `journal_fakes_tests.blood` and
  `scan_fakes_tests.blood` invalid eval filenames; plus the unmerged gates files. No false
  refusal remains; the delete-file refusal is the intended closed row described in F4.

### F6 (Note) - F2 and integration order hold

`tools/integrate.blood` is unchanged since the previous review. Static checks: duplicate
`Verdict:` and `Reviewed-Commit:` lines are refused by `find_unique_field_line`
(`tools/integrate.blood:112-126`), and order is push -> `ls-remote` verification -> local
`merge --ff-only` (`:240-256`). Smoke tests in a scratch repository with a local bare origin:

- Report with `Verdict: PASS` then `Verdict: FAIL`: `ezt integrate feat/x <tip>` exit 1,
  `refused: docs/qa/review-0001-x.md: duplicate 'Verdict:' line.`, local main unchanged.
- Single `PASS` report: exit 0, `main=... verified`, local main and remote main both equal the
  candidate.

### F7 (Note) - Size and dead code

Tool sources shrank from 2419 to 2355 lines (2419 including tests before; 2355 after; non-test
1849 -> 1798), removing the old process-name lists and keeping all new helpers referenced.
No new dead function was found; `tools/lexer.blood` `lower_byte` has one occurrence and
predates this change. F4 is a false comment, not dead code.

## Commands and results

- Built `target/tools/ezt.exe` from `tools.main` on the scratch `chore/gates` copy: exit 0.
- `ezt check all` on `chore/gates`: exit 0; all ten gates OK, with expected test-file notes.
- `ezt check all` on scratch main/feat-ui/feat-engine copies: exit 1 each, results above.
- `blood map --sig 'std.*'` in the scratch copy: 8966-line signature inventory used to find
  `std.os.Libc` and `std.os.unlink`/`std.os.tcp_connect`.
- `blood check`, `blood build app`, and `ezt check all` on the `std.os.Libc` reproduction:
  exit 0 each; executable built but not run.
- `blood check` and `ezt check all` on the C `c_sources`/`winhttp` reproduction: exit 0 each;
  not built or run.
- `ezt check deletion-gateway` and `blood check` on the literal-path `_tests.blood` probe:
  exit 0; note only.
- Scratch integration smoke: duplicate verdict refused with main unchanged; normal pass moved
  main and remote to the candidate.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26. Scratch under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-5/`.

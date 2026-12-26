Verdict: FAIL
Reviewed-Commit: 154914c56527f83efd2e3828d3abc8a5a486d6df

# Review 0024: closing review 0017 (tools)

Scope: lines changed since `8038787a30579133177eaa77f86f33ca3b689c31` in
`tools/gates.blood`, `tools/gateway.blood`, `tools/gateway_tests.blood`, `tools/git.blood`,
`tools/integrate.blood` and `tools/integrate_adv_tests.blood`. Scratch repositories used local
bare origins under `C:/Users/<user>/AppData/Local/Temp/ezc-recheck-tools3/`; the real origin was
never used.

## Findings

### F1 (High) - F1 is not closed: public std Process wrappers outside `std.sys` bypass the gateway

Changed lines `tools/gateway.blood:31-61,266` handle `std.sys` and process-owner pairs well, but
`is_process_pair` only recognizes `Process`, `Command`, `RawCommand`, `ShBuilder`, `ProcSys`,
`PipeChild`, `IoChild` and `ReadPipeChild`, plus `std.sys.*` names. Public std functions outside
those owners that build or run a process are not recognized.

All `std.sys` process surface was enumerated with `blood map --sig 'std.sys.*'` (and
`blood show --sig` for service ops). Every one below was refused in both `app/probe.blood` and
`tools/other.blood` (87 forms plus 31 service ops; each probe line had at least one diagnostic):

- Command/process builders: `std.sys.Command.win_shell`; `std.sys.command`;
  `std.sys.argv_command`; `std.sys.shell_command`; `std.sys.shell_command_for`;
  `std.sys.raw_shell_command_for`; `std.sys.arg`; `std.sys.in_dir`; `std.sys.timeout`;
  `std.sys.RawCommand.new`; `std.sys.RawCommand.in_dir`; `std.sys.ShBuilder.begin`;
  `std.sys.ShBuilder.lit`; `std.sys.ShBuilder.push_str_arg`; `std.sys.ShBuilder.val`;
  `std.sys.ShBuilder.finish`; `std.sys.win_build_command_line`;
  `std.sys.win_command_line_for`; `std.sys.win_build_env_block`; `std.sys.ChildEnv.clear`;
  `std.sys.SpawnOptions.piped`.
- Runners and process control: `std.sys.Process.run`; service ops
  `std.sys.Process.run_status`, `.self_path`, `.pid`, `.kill`, `.ignore_sigpipe`, `.exit`;
  `std.sys.allows_native_spawn`; `std.sys.actions_dir`; `std.sys.inherited_env`;
  `std.sys.run_argvs`; `std.sys.run_batch`; `std.sys.run_batch_each`;
  `std.sys.run_bytes_batch`; `std.sys.run_capture_batch`; `std.sys.run_prepared_batch`;
  `std.sys.run_bytes`; `std.sys.run_raw_inherit`; `std.sys.spawn_io`; `std.sys.spawn_stdin`;
  `std.sys.spawn_stdin_raw`; `std.sys.spawn_stdout_raw`; `std.sys.exec_replace`;
  `std.sys.peek_child_exit`; `std.sys.wait_no_reap`; `std.sys.slot_spawn_error`;
  `std.sys.ignore_sigpipe_scoped`.
- Child handles: `std.sys.IoChild.abort`, `.abort_if_cancelled`, `.close`, `.close_exit`,
  `.close_stdin`, `.detach`, `.pid`, `.read_stderr_some`, `.read_stderr_within`,
  `.read_stdout_some`, `.read_stdout_within`, `.try_wait`, `.wait`, `.wait_within`,
  `.write_all`, `.write_some`; `std.sys.PipeChild.abort`, `.close`, `.close_exit`,
  `.close_stdin`, `.pid`, `.read_some`, `.read_stderr_some`, `.read_within`, `.write_all`;
  `std.sys.ReadPipeChild.abort`, `.close`, `.pid`, `.read_some`, `.read_within`.
- Remaining process helpers: `std.sys.SigpipeGuard.reraise`, `.restore`;
  `std.sys.WatchedSpawn.hold`, `.release`.
- `std.sys.ProcSys` service ops: `wait`, `actions_init`, `actions_destroy`, `actions_open`,
  `actions_dup`, `actions_dir`, `pipe`, `pipe2`, `kill`, `send_signal`, `signal`,
  `darwin_sigaction`, `linux_sigaction`, `_exit`, `spawn_attrs`, `execve`, `attrs_init`,
  `attrs_destroy`, `attrs_flags`, `attrs_pgroup`, `attrs_sigmask`, `attrs_sigdefault`, `sigmask`,
  `sigpending`, `waitid`.

However `blood map --sig 'std.*'` also lists public wrappers that require `std.sys.Process` or
start a child process, and these are **not** refused by the gateway:

- Process-running wrappers: `std.perf.PerfSampler.sample_exec` (spawns `bin` with `args`);
  `std.test.assert_clang_c11`; `std.test.make_dir_link`; `std.test.make_dir_link_in`;
  `std.test.try_make_file_link`; `std.test.try_make_file_link_in`.
- Test trap-child helpers: `std.test.run_child`, `std.test.child_report`,
  `std.test.expect_clean`, `std.test.expect_exit`, `std.test.expect_trap`,
  `std.test.expect_trap_kind`, `std.test.expect_trap_msg`, `std.test.wait_status` (these require
  `TrapChild`, not `Process`; they fork a test child of the same program, cannot select an
  executable, and are not counted as a deletion bypass).

Reproductions (each scratch repository had only a local bare origin):

1. `app/main.blood`:
   `provide { std.sys.Host } { try { std.test.make_dir_link("x", "y")? } catch { std.sys.IoError { .. } => { return 1 } } }`
   with package entry `app.main`. `blood check` exit 0 (`ok: check`); `ezt check
   deletion-gateway` exit 0 (`deletion-gateway: OK`). `Host` is in `is_safe_std_sys`
   (`gateway.blood:33`), provides `Process` at the root, and the wrapper token is not matched.
   On Windows `make_dir_link` runs `cmd.exe /d /s /c mklink /J`.
2. `tools/other.blood`:
   `pub fn bad() -> bool needs { std.sys.Process } { let _ = std.perf.PerfSampler.sample_exec("cmd.exe", ["/c", "echo hi"], 0, 0); true }`
   in a tools package with `.Process`. `blood check` exit 0; `ezt check deletion-gateway`
   exit 0. The `in_tools && meth == "Process"` exception at `gateway.blood:57` allows the
   `needs` token in every `tools/*.blood`, and `PerfSampler.sample_exec` is not matched. The
   same bypass works for `std.test.make_dir_link` in `tools/other.blood` (`blood check` exit 0,
   `ezt check deletion-gateway` exit 0; it executes `cmd.exe` on Windows).
3. In a non-`tools` app function with `needs { std.sys.Process }`, the six Process wrappers are
   refused only because the `sys.Process` token is flagged on the `needs` line, not because the
   wrapper is recognized; root `provide { std.sys.Host }` has no such token (case 1).

### F2 (Medium) - Closed

`tools/integrate.blood:112-136` now rejects duplicate fields. Scratch `ezt integrate` runs with
local bare origins and a minimal passing `just check-all`:

- Normal single-field report with LF: exit 0, `main=... verified`, main moved.
- Normal single-field report with CRLF: exit 0, `main=... verified`, main moved.
- Two verdicts (`PASS` then `FAIL`, `FAIL` then `PASS`, and `PASS` twice): exit 1,
  `refused: docs/qa/review-0001-x.md: duplicate 'Verdict:' line.`, main unchanged.
- Duplicate matching or different commit lines: exit 1, `refused:
  docs/qa/review-0001-x.md: duplicate 'Reviewed-Commit:' line.`, main unchanged.

### F3 (Medium) - Gates falsely refuse current feat/ui and feat/scan code

Scratch copies were made from `feat/ui` at `1ebade512f9810d08d40a425e4afbd37e2814e90` and
`feat/scan` at `186cad6720e693d02b2f7ded2e9eeed4fa44d5f6`, each cloned from its own local bare
origin. Running `ezt check all` exits 1 on both.

False refusals:

- **feat/ui `assets/tex/hatch.z`** — `line-endings` claims `CR line endings; convert to LF`.
  The file is zlib-compressed binary data (165 bytes, `78 da ...`); the 0x0D byte is payload,
  not a line ending. `check_line_endings` only skips data containing NUL, so this is a false
  refusal.
- **feat/ui `app/native.c:62,63`** — `deletion-gateway` reports `C symbol 'system' forbidden
  outside allowlist.` The C source declares `DWORD_PTR left = 0, system = 0, few = 0;` and
  passes `&system` to `GetProcessAffinityMask`; `system` is a local variable, not the libc
  function. The token-only C scanner cannot distinguish declarations from calls.
- **feat/scan `platform/package.blood:8`** — `deletion-gateway` reports `ffi.symbols pattern
  'CreateFileW' permits dangerous symbol.` The same gate explicitly allows `CreateFileW` in
  `platform/win.blood:12` (and `blood-win32` documents the package `ffi.symbols` list as the
  required symbol admission); refusing the platform manifest's declaration of the symbol it
  is allowed to use is inconsistent.
- **feat/scan `platform/win_tests.blood`** — `deletion-gateway` reports:
  `Process`/`Command.win_shell` at lines 4, 5, 8, 147 (`sys.Process`, `Process.run`,
  `sys.Command`, `Command.win_shell`), and `Fs` mutations at lines 14, 20, 46, 62, 63, 98, 112,
  136, 137, 152, 174, 194, 234 (`sys.write_text`, `Fs.make_dir_all`, `Fs.remove_tree`). The file
  is a `@target(os: "windows")` test suite with `test_caps: [.Process, .Scheduler]` in
  `platform/package.blood`; its `TempDir` paths are passed through `str` helper parameters
  (`home(t.path())`, `write(path)`, `sh(line)`), so the lexical check cannot see the TempDir
  provenance. These are legitimate TempDir-scoped tests, not product process or filesystem
  access, and are false refusals. The same applies to the test-layer `Disk.Churn` calls.

Other `ezt check all` failures on those scratch copies were branch gaps, not false refusals:
the branches predate `tools/` and the new CI/justfile/`.claude/skills` additions, and
`feat/scan` has `regressions/scan_fakes_tests.blood` (a helper library, not an eval id name).

### F4 (Medium) - Closed

`tools/gateway.blood:229-237` refuses `GetProcAddress` in C outside `platform/`:

- Scratch `app/native.c` and `app/native.h` containing `GetProcAddress(0, "DeleteFileW")`:
  `ezt check deletion-gateway` exit 1, two `C symbol 'GetProcAddress' forbidden outside
  allowlist.` diagnostics.
- Scratch `platform/win.c` containing `GetProcAddress(0, "SHQueryRecycleBinW")`: exit 0,
  `deletion-gateway: OK`.

## Notes

- `ezt check all` on the gates worktree itself at `154914c` exits 0 (all ten gates OK).
- No tool source was edited during this review; the only worktree change is this report.
- The changed gateway is close for the `std.sys` surface, but the F1 wrapper bypass and the
  feature-branch false refusals above keep this review from closing.

## Commands and results

- `blood map --sig 'std.sys.*'` / `blood show --sig` — enumerated the process APIs and service
  operations listed above.
- `blood map --sig 'std.*'` — found `PerfSampler.sample_exec` and the `std.test` wrappers.
- Probe gateway on 101 public function forms in `app/probe.blood` and `tools/other.blood`:
  87 flagged in each, 14 unflagged (6 Process wrappers, 8 trap-child test helpers); 31/31
  Process/ProcSys service ops flagged.
- Scratch `apphost` and `tools/other` packages: `blood check` exit 0; `ezt check
  deletion-gateway` exit 0 for the wrapper bypasses.
- F2 scratch integration repo: LF/CRLF normal reports exit 0 with main moved; duplicate
  Verdict/Reviewed-Commit cases exit 1 with main unchanged.
- Scratch C probe: app `.c`/`.h` GetProcAddress exit 1; `platform/win.c` exit 0.
- Scratch `feat/ui` and `feat/scan` copies: `ezt check all` exit 1 with the false refusals
  listed in F3.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26. Scratch work under
`C:/Users/<user>/AppData/Local/Temp/ezc-recheck-tools3/`.

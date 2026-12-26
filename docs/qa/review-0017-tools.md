Verdict: FAIL
Reviewed-Commit: e73133935d64a4c5c30188199d696b63eb483674

# Re-review: corrected tools (review 0017)

Scope: `9f7ab73..e731339` tools changes (`integrate.blood`, `gateway.blood`, `git.blood`, `gates.blood`, `main.blood`, `tokens.blood`, tests), plus the F1-F9 reproductions from `docs/qa/review-0008-tools.md` in throwaway repositories with local bare origins. All scratch work was under `C:/Users/<user>/AppData/Local/Temp/ezc-recheck-tools/`; the real repository and origin were not used.

## Findings

### F1 (High) - Deletion gateway still misses ordinary Process/shell APIs

`tools/gateway.blood:28-33` (`is_process_pair`) only flags `Process.run/run_status/spawn_io/kill`, `Command.win_shell`, and `std.sys.command/spawn_io`. The public wrappers that construct or run commands are not covered.

Reproduction: a scratch package accepts and compiles this valid code (`blood check` -> `ok: check`, exit 0), while `ezt check deletion-gateway` reports `deletion-gateway: OK`, exit 0:

```blood
namespace app
pub fn bad() needs { std.sys.Env, std.sys.Process } fails { std.sys.IoError } {
    let c = std.sys.shell_command("cmd /c rd /s /q C:\\x")
    let _ = std.sys.run_bytes(c, 10000)?
}
```

Also `std.sys.shell_command("cmd /c rd /s /q C:\\x")` alone reports `deletion-gateway: OK`; `std.sys.run_batch`, `std.sys.spawn_stdin`, and `std.sys.run_bytes` all return `deletion-gateway: OK` in the gateway check. These are ordinary public std operations, not obfuscation. The old direct `std.sys.Process.run_status`, `ShellExecuteW`, `WinExec`, `CreateProcessW`, and `Command.win_shell` controls are now caught, but the allowlist is incomplete.

Eval: none for the missed wrappers.

### F2 (Medium) - Contradictory review reports with two verdict lines are accepted by first line

`tools/integrate.blood:118-135` (`find_field_line` / `verify_review_file`) returns the first matching line and never rejects extra or conflicting verdict/commit lines.

Reproduction in a throwaway repo:
- Report content `Verdict: PASS\nVerdict: FAIL\nReviewed-Commit: <reviewed>\n`: `ezt integrate` exits 0 (`main=... verified`); `main` and `origin/main` move.
- Reversed `Verdict: FAIL\nVerdict: PASS...`: refused (`latest verdict is FAIL`).

A report containing both PASS and FAIL must not pass because PASS happens to come first; fail closed on duplicate/conflicting verdict or `Reviewed-Commit` lines. CRLF reports (single verdict) are accepted correctly. Eval: none.

## Re-check of review 0008 F1-F9

All old reproductions were repeated and now behave as intended except the gateway gaps above:

- **F1** leading-space path ` docs/qa/evil.blood`: refused, `non-plain path refused: ' docs/qa/evil.blood'.`; main/origin/candidate unchanged.
- **F2** direct `std.sys.Process.run_status` and Win32 `ShellExecuteW`/`WinExec`/`CreateProcessW`: now flagged. **Still fails for the wrappers in F1 above.**
- **F3** whitespace/newline/comment between dot tokens: `std.sys.Fs /* comment */ . remove(p)` and newline/dot variants are now flagged (`'Fs.remove' allowed only in platform/platform.blood...`).
- **F4** extern service string `= "DeleteFileW"`: now flagged (`extern symbol 'DeleteFileW' forbidden here.`).
- **F5** deleting `regressions/weird_tests.blood` or nested `regressions/sub/q0001_x_tests.blood`: now both refused (`regression eval deleted without a 'Regression-Change...' trailer`). Editing a valid eval with a proper final-paragraph trailer lands; rename without trailer refused as deleted.
- **F6** pre-receive rejection, post-receive deletion (empty `ls-remote`), and post-receive moving remote main: all exit 1 with **local main unchanged** and candidate cleaned. Empty ls-remote message says `local main was NOT moved`; remote deletion is the hook's own effect. This matches the corrected order.
- **F7** missing `platform/package.blood` / `app/package.blood`: `ezt check architecture` exits 1 with missing manifest messages. Individual gates in an empty repo now return `no matching files found` and exit 1 (file-size, line-endings, spec-names, regressions, deletion-gateway, links, architecture, features).
- **F8** invalid UTF-8 bytes in `app/evil.blood` with `DeleteFileW`: `ezt check deletion-gateway` reports `app/evil.blood: invalid UTF-8.`, exit 1.
- **F9** mixed `MemFs` + `Host` and TempDir-parameter cases are covered by passing `gateway_tests` (33 Blood tests pass overall); gateway tests now reject Host inside the mixed test and arbitrary-path helper while accepting `tmp.join("a")`.

## New variants checked

- **Non-ASCII path**: reviewed `naïve.txt` lands and passes; unreviewed `ünreviewed.txt` after review is refused (`unreviewed changes after ...: ünreviewed.txt`).
- **Renames**: renaming reviewed `a.txt` into `docs/qa/moved.txt` after review is refused as unreviewed `a.txt`; regression rename without trailer refused as deleted.
- **Symlinks**: a symlink blob added after review with `core.symlinks=false` commits and is cleanly refused as `unreviewed changes ... evil.link`. A symlink used as a review report is read as blob content and cannot bypass the verdict/commit check.
- **Submodules/gitlinks**: a gitlink added after review is refused (`unreviewed changes ... sub`).
- **Tab/newline paths**: Git for Windows rejects adding tab/newline paths (`Invalid path`). The pure `is_plain_path` rejects bytes `< 32`; existing tests cover newline and leading-space/tab controls.
- **Imported alias of Fs**: Blood has no `import`/`use` (`syntax_error`); `let f = std.sys.Fs` and `let g = std.sys.Fs.remove` are refused (`unsupported closure`). No alias evasion found.
- **C `GetProcAddress`** (limit): `app/native.c` with `GetProcAddress(h, "DeleteFileW")` gives `deletion-gateway: OK`, exit 0; direct `DeleteFileW(p)` in C is flagged. The C scanner checks only identifier tokens, not dynamic symbol strings. Treat dynamic C resolution as a hostile/exotic limit unless C is introduced as a build input.
- **Push answer verification**: source order is now push -> `ls-remote` verification -> `git merge --ff-only`; pre-receive reject/empty-remote/remote-moved hooks all leave local main untouched. A post-receive hook exiting 1 after a successful push is ignored by Git; the push is verified normally and local main matches the verified remote. No failure path observed moves local main before remote verification.

## Size and runtime

- `ezt check all`: 0.071 s wall; all ten gates complete together. `just check-all`: 8.09 s (mostly Blood test/build), exit 0; 33 Blood tests passed.
- Tool sources total 2356 lines including 532 test lines: acceptable for the added tokenizer, gateway rules, and adversarial tests. Code that can go or be simplified:
  - `tools/git.blood:6` `refused` helper is unused.
  - `tools/gates.blood:182` `is_eval_path` is unused after regression protection moved to `is_protected_regression`.
  - `tools/lexer.blood:88-254` (`strip_blood` comment/string scanner) and `tools/tokens.blood:1-154` duplicate comment/raw-string/string scanning; one scanner could serve both.
  - `run_single_gate`/`check_architecture` emit duplicate missing-file and missing-manifest messages for absent package files (`main.blood` read + `gates.blood`), which can be collapsed.
  - `tools/integrate.blood` is 287 lines, close to the 300-line project limit; the next addition should split `verify_review`/`verify_regressions`.

## Commands and results

- Worktree `F:/Trabajo/ezcleaner/.worktrees/gates` at `e73133935d64a4c5c30188199d696b63eb483674`: `just check-all` exit 0 (`blood check` ok, `blood lint` 0 findings, `blood test` 33 passed, all 10 gates OK, 8.09 s).
- `./target/tools/ezt.exe check all` exit 0, 0.071 s.
- Scratch throwaway repos: every hook/integration/path/gateway reproduction above recorded with exit code and main/origin/candidate state.
- No user names appear in this report; `docs/qa/review-0008-tools.md` had its two scratch paths changed to `C:/Users/<user>/...` and nothing else changed there.

Verdict: FAIL
Reviewed-Commit: 9f7ab73811df1b6ebd89cb6d9641fe0aa85f15d1

# Review: repository tools ported to Blood (chore/gates)

Scope: tools/integrate.blood, tools/gateway.blood, tools/gates.blood, tools/checks_ext.blood, tools/meta_gates.blood, tools/lexer.blood, tools/git.blood, tools/main.blood, tests, justfile, CI, and rule-by-rule comparison with `git show aaf834f2d8314f2b1ca1e6bb1fc8ac46c442ed99:scripts/integrate.py`.

## Findings

### F1 (High) - Unreviewed change outside `docs/qa/` lands through a leading-space path

- `tools/git.blood:45` (`git_run` trims stdout), `tools/integrate.blood:67-75` (`changed_files` trims every path line), and `tools/integrate.blood:149-152` (`starts_with("docs/qa/")`).
- Reproduction (throwaway repo + bare origin, all under `C:/Users/<user>/AppData/Local/Temp/ezc-gates-review/`):
  - Branch `feat/x`: commit `a.txt`, commit PASS review pointing at it, then commit a path ` docs/qa/evil.blood` (directory ` docs/qa`, leading space).
  - `git diff --name-only main..<tip>` prints ` docs/qa/evil.blood` with the leading space.
  - `ezt integrate feat/x <tip>` exits 0 (`main=... verified`); `main` and `origin/main` move, and ` docs/qa/evil.blood` is present on `main`.
- `git_run`/`changed_files` turn that path into `docs/qa/evil.blood`, so the unreviewed file is treated as an allowed docs/qa change. It must be refused as `unreviewed changes after ...`. Use raw NUL-framed (`git diff -z`) parsing without trimming.
- Eval: none.

### F2 (High) - Deletion gateway never checks Process or shell use

- `tools/gateway.blood:8-51`: `fs_mut_symbols` and `win32_danger_symbols` contain only Fs mutation and Win32 delete/registry symbols. There are no `std.sys.Process`/`std.sys.Command` symbols, no shell names, and no Win32 process/shell APIs (`ShellExecute*`, `WinExec`, `CreateProcess*`). `tools/gateway_tests.blood` has no such tests.
- Reproduction: in a temp git repo, `app/evil.blood` containing
  `std.sys.Process.run_status(cmd)` with `program: "cmd.exe", args: ["/c", "rd", "/s", "/q", p]`
  gives `ezt check deletion-gateway` -> `deletion-gateway: OK`, exit 0. A file with `ShellExecuteW`, `WinExec`, and `CreateProcessW` also gives OK/exit 0. `app/package.blood` has no caps restriction, so app can invoke this outside `platform/`.
- Eval: none.

### F3 (High) - Deletion gateway bypassed by whitespace/line breaks around `.`

- `tools/gateway.blood:139-153` scans for contiguous symbol strings (`Fs.remove`, `OpenHow.Truncate`, ...). Blood accepts whitespace/newlines around `.`:
  - Compiled valid package (`blood check` exit 0): `std.sys.Fs\n    .remove(p)?` and `std.sys.Fs . remove(p)?` with `needs { std.sys.Fs } fails { std.sys.IoError }`.
  - In a temp repo, `app/evil.blood` with those calls and with `std.sys.OpenHow . Truncate` gives `ezt check deletion-gateway` -> `deletion-gateway: OK`, exit 0.
  - The contiguous control `std.sys.Fs.remove(p)?` is correctly flagged (exit 1), proving the bypass is whitespace-only.
- Eval: none.

### F4 (High) - Deletion gateway misses Win32 delete symbols declared in `extern service` strings

- `tools/gateway.blood:159` calls `strip_blood(text, true)`, which blanks string contents before scanning. In Blood, an extern service names its C symbol in a string.
- Reproduction: temp repo `app/evil.blood`:
  `pub extern service Evil { fn del(p: str) = "DeleteFileW"; }`
  `ezt check deletion-gateway` -> `deletion-gateway: OK`, exit 0. A direct `DeleteFileW(p)` call in the same file is flagged.
- Eval: none.

### F5 (High) - Regression protection is narrower than the Python original

- `tools/integrate.blood:87-100` (`eval_blobs` uses `is_eval_path`) and `tools/gates.blood:139-160`: only direct `regressions/` files whose names pass strict `eval_id_of` (`<1 lowercase + 3/4 digits>_<underscore-slug>_tests.blood`) are protected. Python original used `^regressions/.+_tests\.blood$`.
- Reproduction: base `main` contains `regressions/weird_tests.blood` (matches Python, fails `eval_id_of`); branch deletes it, adds `a.txt`, adds PASS review; `ezt integrate` exits 0 and moves `main`/`origin/main` without a trailer. Same result for nested `regressions/sub/q0001_x_tests.blood`. Both must be refused as deleted regression evals.
- Eval: none (existing regression deletion test only uses the strict valid name `q0001_x_tests.blood`).

### F6 (High) - Push/ls-remote failure leaves local `main` moved

- `tools/integrate.blood:264-274`: local `main` is fast-forwarded at line 264 before `git push` (269) and `ls-remote` verification (270).
- Reproduction A: temp repo with bare origin `pre-receive` hook `exit 1`; branch has valid reviewed change; `ezt integrate` exits 1 with `refused: git ... push ... (pre-receive hook declined)` but local `git rev-parse main` is the candidate, not the old main, while origin stays at base.
- Reproduction B (empty ls-remote): bare origin `post-receive` hook deletes `refs/heads/main`; `ezt integrate` exits 1 with `refused: ls-remote returned empty output for origin refs/heads/main.`, but local `main` moved to the candidate and origin/main is empty. This violates "refused with main untouched" for the empty-ls-remote case.
- Eval: none.

### F7 (Medium) - Architecture gate silently passes missing manifests ("no files found")

- `tools/gates.blood:119-135` + `tools/main.blood:13-24`: fixed files are read via `read_or_empty` (missing -> `""`); `check_pkg_deps` only inspects present text and does not require `platform/package.blood` or `app/package.blood` to exist. Python original explicitly emitted `missing package manifest` for core/platform/app.
- Reproduction: temp repo with valid `workspace.blood` members `core,platform,app,regressions,tools`, `core/package.blood` (caps []), `tools/package.blood`, and no `platform/` or `app/` manifests: `ezt check architecture` -> `architecture: OK`, exit 0.
- Related vacuous passes: in an empty git repo, individual `ezt check file-size`, `line-endings`, `spec-names`, `regressions`, `deletion-gateway`, and `links` all print `OK` and exit 0 with zero files; `ezt check all` does fail on the missing fixed files. If a gate must not report OK with zero files, the file-scanning gates need a guard.
- Eval: none.

### F8 (Medium) - Invalid UTF-8 `.blood` files are skipped with a warning and gate exits 0

- `tools/main.blood:21-24`: `std.Malformed` on `read_text` prints `warn: invalid UTF-8` and returns `""`; scanners then see no code.
- Reproduction: temp repo `app/evil.blood` bytes `\xff\xfe\nfn bad() { DeleteFileW(p) }\n`: `ezt check deletion-gateway` prints `warn: invalid UTF-8 ...`, then `deletion-gateway: OK`, exit 0. The same content in valid UTF-8 is flagged. A malformed source should fail the gate rather than be treated as empty.
- Eval: none.

### F9 (Medium) - Gateway test/TempDir exemptions are broader than their intent

- `tools/gateway.blood:79-113`: a `test` body containing the token `MemFs` or `TempDir` anywhere is exempted wholesale (lines 93-96), and in `_tests.blood` any `fn` whose signature contains `TempDir` is exempted wholesale (lines 101-109).
- Reproduction: `app/evil.blood` with a test containing an empty `provide { std.sys.MemFs } { }` followed by `provide { std.sys.Host } { std.sys.Fs.remove("C:\\real")? }` -> `ezt check deletion-gateway` OK, exit 0. `app/helper_tests.blood` with `fn h(t: std.test.TempDir, p: str) ... { std.sys.Fs.remove(p)? }` -> OK, exit 0 despite deleting arbitrary `p`.
- Eval: none.

### F10 (Minor) - Coverage lost compared with Python tests; style over the function guideline

- Python `scripts/tests/test_check.py` had positive assertions for `RemoveDirectoryW` and `RegDeleteKeyW`; Blood `tools/gateway_tests.blood:25-26` only positively checks `DeleteFileW` and `RegSetValueExW` (and `RegDeleteKeyW` only appears inside a comment/string at line 6). Everything else from the original Python integrate/check tests appears ported; Blood adds tests for untracked gate output, trailer body mentions, and empty `ls-remote`. New tests are needed for F1-F9.
- Files are all within 300 lines (largest `tools/integrate.blood` 276, `tools/lexer.blood` 254), but several functions exceed the "about 50 lines" guideline: `check_features` `tools/checks_ext.blood:4-120` (~117 lines), `strip_blood` `tools/lexer.blood:88-176` (~89 lines), `integrate_hook` `tools/integrate.blood:205-276` (~72 lines). No large-scale duplication beyond the unavoidable symbol lists, though `safe_test_spans`/`candidate_fn_spans`/`scan_symbol_list` share scanner patterns.
- Minor strictness differences from Python: `regression_change_trailers` requires at least two reason words in the final trailer paragraph and rejects Python-valid one-word reasons (safer against body mentions); `is_hex40` accepts uppercase A-F in `Reviewed-Commit`; `find_field_line` trims trailing spaces from `Verdict:`/`Reviewed-Commit:` lines.

## Verified behaviors that passed

All in throwaway repos under `C:/Users/<user>/AppData/Local/Temp/ezc-gates-review/` with local bare origins; the real repository/origin was not touched.

- Refused with local `main`, `origin/main` and candidate directory unchanged: FAIL after PASS (`latest verdict is FAIL`); PASS naming base commit (`unreviewed changes`); PASS naming nonexistent commit (`not in the branch`); deleted report (`review report was deleted`); code commit after review (`unreviewed changes`); deleted/edited valid regression; moved branch / wrong tip; `origin/main` differs local `main`; main-branch overlap; gate exit 1 (`the gate failed on the merged candidate`); gate creates untracked file or modifies tracked file (`the gate modified the candidate`).
- Positive: normal reviewed branch lands and remote matches; edited valid regression with a proper `Regression-Change: <path> <reason>` trailer lands; branch name with shell characters `feat/a&b;c$d(e)` and repo path/file containing spaces and `&;$(...)` integrated without shell execution.
- Build/gate guard: clean clone with missing `target/tools/ezt.exe` built it; touching a `tools/*.blood` source rebuilt it; broken source with a stale `ezt.exe` exited 1 without running the old binary; missing `ezt.exe` with broken source exited 1 and created no executable.
- Deletion controls: direct `std.sys.Fs.remove` and direct `DeleteFileW` flagged exit 1.

## Commands, environment, results

- Environment: Windows 11 x86-64; Blood 0.0.23; just 1.60.0; Python 3.13.2; date 2026-12-26.
- In worktree `F:/Trabajo/ezcleaner/.worktrees/gates` at `9f7ab73811df1b6ebd89cb6d9641fe0aa85f15d1`:
  - `just check-all` -> `blood check` ok; `blood lint` 0 findings; `blood test` `ok listed=0 picked=23 executed=6 passed=23 failed=0 skipped=0 refused=0 cached=17`; `links` fails exit 1 with `AGENTS.md: broken link '.claude/skills/'` (expected on this branch alone; brief says folder is on main).
  - `blood test` covers tools tests (23 passing).
- Adversarial and gateway/build checks listed above were run in scratch clones/repos outside the worktree; outputs noted per finding.

## Evidence still pending

- Regression evals/tests for F1-F9 are not present; each finding needs a deterministic test in `tools/*_tests.blood` or `regressions/` committed with its fix. No safety-critical behavior can be certified until at least F1-F6 are fixed and the corresponding negative cases pass.

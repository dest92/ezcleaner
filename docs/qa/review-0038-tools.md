Verdict: FAIL
Reviewed-Commit: 4d7fcde44a87befd0b31287841552c7be6f2a55a

# Tools review 0038: final check before main

Scope: `chore/gates` at `4d7fcde44a87befd0b31287841552c7be6f2a55a`, including
`tools/allowlist.blood`, `tools/integrate.blood`, `tools/README.md`, `README.md`,
`AGENTS.md`, `justfile`, and the `regressions/package.blood` delta from `main`
`c4361d59ba299542185e3185579f9a49d59c6be3` (where `scripts/integrate.py` still
exists). Scratch work was under `F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-8/`.
No push to the real repository, no real clean, no deletion outside throwaway
repositories. All throwaway repositories used local bare origins.

## F1 (High) - The documented first integration is refused: `regressions/package.blood` changed without a trailer

The branch changes `regressions/package.blood` from `main` (platform test
dependency caps `.Fs, .Env, .Clock` -> `.Fs, .Clock`, introduced in
`84667a565a74f9493a39bd854439477ea4dfb4fb`) and carries **no**
`Regression-Change:` trailer in `main..HEAD`.

`tools/integrate.blood:39-43` (`is_protected_regression`) returns true for
every path under `regressions/`, including `regressions/package.blood`.
`verify_regressions` (`tools/integrate.blood:222-238`) therefore demands a
trailer for the manifest change. `tools/integrate_tests.blood:47-56` and
`tools/integrate_adv_tests.blood` explicitly pin this broad scope
(`is_protected_regression("regressions/package.blood")` is true).

Reproduction in a throwaway repository under the scratch directory:

1. Seed `main` at `c4361d59ba299542185e3185579f9a49d59c6be3` (it contains
   `scripts/integrate.py`), and a `chore/gates` branch built from
   `4d7fcde44a87befd0b31287841552c7be6f2a55a` plus a temporary PASS review
   report commit (for fixture purposes only).
2. Build `ezt.exe` from the branch with
   `sh _briefs/heavy.sh blood build tools.main -o target/tools/ezt.exe`.
3. From the clean `main` checkout, run
   `./target/tools/ezt.exe integrate chore/gates <branch-tip>`.

Result: exit 1, stdout empty, stderr

```text
refused: regressions/package.blood: regression eval changed without a 'Regression-Change: <path> <reason>' trailer (at least 2 words).
```

Local `main` and `origin/main` remain `c4361d59ba299542185e3185579f9a49d59c6be3`;
no candidate worktree remains. This blocks the first integration described in
`tools/README.md`; `just integrate` from `main` also cannot land this branch
without fixing it.

Control: adding a `Regression-Change: regressions/package.blood <reason>` line
to the fixture review commit message (not done on the real branch) made the
same exact workflow exit 0: `main=604c77c31023e8a8624175327ca1d6b92c4171fa
verified`; local and remote `main` matched, `scripts/integrate.py` was removed,
`tools/integrate.blood` was present, `status --short` stayed empty, and the run
took 31.43 s. This isolates the missing trailer as the blocker.

Fix options: add a valid `Regression-Change: regressions/package.blood ...`
trailer on the branch (and obtain a fresh review for the changed tip), or make
the verifier protect actual evals while excluding the manifest, with matching
tests and documentation. Do not simply relax protection of real eval files.

Note: `docs/rdd.md:29` describes the check as "Every eval on main has the same
blob hash", while the implementation and its tests intentionally cover every
file under `regressions/`. The integration error also calls the package
manifest a "regression eval"; clarify the wording when fixing F1.

## Verified passing items

1. **B1-B4 stay closed (review 0030).**
   - B1: added `platform/evil_tests.blood` with `provide { std.os.Libc }` and
     `std.os.unlink`, and `crash/evil.blood` with `std.os.Libc` /
     `std.os.Errno` / `std.os.unlink`. `ezt check deletion-gateway` exited 1
     with `std.os.Libc` / `std.os.unlink` not allowed in the `test` and
     `crash` rows and `std service 'Libc' forbidden here`.
   - B2: `platform/evil.blood` calling `DeleteApi.dispose`,
     `DeleteApi.hold_at`, and `Kernel32.create_file` all produced
     `forbidden here` diagnostics, exit 1.
   - B3: `ez_wait_for_frame` is in the `app/main.blood` owner row
     (`tools/allowlist.blood:21`); `ezt check all` exited 0 with no
     `ez_wait_for_frame` diagnostic.
   - B4: the nested `rfind("\\")` form is tested in
     `tools/gateway_tests.blood:143` and `ezt check all` on the branch exits 0;
     no literal-real-path false error remains.

2. **Pure `std` namespace list.**
   `is_pure_std_ns` (`tools/allowlist.blood:60-67`) allows whole namespaces
   `sync`, `tasks`, `time`, `path`, `compress`, `Tape` (plus scalar/collection
   namespaces). Signatures were enumerated with `blood map --sig 'std.<ns>.*'`.
   The effect-bearing names are guarded by explicit capability/calls that the
   compiler forces and the gateway checks:
   - `std.path.resolve` needs `std.sys.Fs`; `std.path.resolve_link` only
     manipulates the pure `ResolveWalk` state. `std.path` has no `Env` service
     use (`temp_base_of_in` takes the environment string as a parameter).
   - `std.compress.gzip.Reader.next` and `decompress_fd` need
     `std.os.Libc`, which is rejected by every non-tools std row. `Reader.open`
     only accepts a `std.os.BorrowedFd`; no `BorrowedFd` can be obtained in
     product `app`/`core` without `std.os` or an already-allowed Fs capability.
   - `std.sync.IoSlot.*` and `wait_any` need `std.sys.Poll`, which no std row
     allows; the in-memory channel/mutex/atomic/latch APIs have no OS file,
     network, process or environment access. `Channel.recv_timeout` has no
     file/network/process/environment operations.
   - `std.time.wall_ns`, `Timer.*`, `sleep`, `local` need `std.sys.Clock`;
     clock is allowed only where the row already grants it. No environment or
     process access.
   - `std.tasks` concurrent APIs need `Tasks` (`.Scheduler` capability is
     enforced by package/test caps; only `platform` tests grant it).
     `fiber_spawn`/`fiber_sleep` are inline/VM cooperative helpers (native runs
     `fiber_spawn` to completion) and do not create an OS process; `std.tasks`
     has no file, network, or process-command APIs.
   - `std.Tape` is pure replay/draw-state; no effectful signatures.
   There is no pure-list path to files, network, processes or environment
   without the corresponding capability reference. This is a note, not a
   failure: some names in the listed namespaces are effectful *when called with*
   their required capability (for example `std.path.resolve` in `platform` or
   tests), but the capability lint/compiler and gateway reject the unreviewed
   rows. `tools` non-test files intentionally have no std row, but their package
   caps list `[.Fs, .Process, .Env, .Stdio]` and they are the gate implementation.

3. **Gates in the worktree.**
   `sh F:/Trabajo/ezcleaner/.worktrees/_briefs/heavy.sh just check-all` in
   `F:/Trabajo/ezcleaner/.worktrees/gates` exited 0 (22.64 s):
   `blood check` ok, `blood lint` ok (0 findings), `blood test`
   `listed=0 picked=225 executed=162 passed=225 failed=0 skipped=0 refused=0 cached=63`,
   all ten repository gates OK (`file-size`, `line-endings`, `spec-names`,
   `just-recipes`, `toolchain`, `architecture`, `deletion-gateway`, `features`,
   `regressions`, `links`), and the `formal` recipe ran
   `blood test` with `picked=4 executed=4 passed=4`.
   The formal gate is wired into `just check-all` at `justfile:59`. To prove its
   failure fails the whole, a temporary failing test
   `formal/gate/zz_fail_tests.blood` was added in the scratch copy: `just
   check-all` exited 1 with
   `gate.zz formal failure must fail check-all` failed and
   `recipe 'formal' failed on line 53 with exit code 1`; the other Blood tests
   passed 225/225. The temporary file was removed.

4. **Integration refusal cases (local bare origins).**
   With a good reviewed branch, local and remote `main` moved to the verified
   candidate (`main=f52b2a17a31632365c794eb0db73d4a39b762d7e verified`) and the
   branch file landed. The following all exited 1 with both local and remote
   `main` unchanged and no candidate worktree left:
   - FAIL verdict: `latest verdict is FAIL.`
   - stale unreviewed commit after the reviewed commit:
     `unreviewed changes after ...: b.txt`
   - changed `regressions/q0001_x_tests.blood` without trailer:
     `regression eval changed without a 'Regression-Change: <path> <reason>' trailer (at least 2 words).`
   - dirty `main`: `the main checkout is not clean.`
   - remote advanced in another clone:
     `origin/main and local main differ; reconcile them first.`
   First integration with the branch's actual content fails as F1 above.

## Documentation check

`README.md`, `AGENTS.md`, `tools/README.md`, `justfile`, and `docs/rdd.md`
otherwise match the implementation: no Python requirement remains in the
branch README/AGENTS; `tools/integrate.blood` and `tools/` layout are named
correctly; `just check-all` includes repository gates and `formal`; the first
integration procedure works mechanically once a valid branch (with the F1
trailer) is supplied. Notes, not separate failures: `AGENTS.md:36` still omits
PowerShell 7 from its prerequisite list while `justfile` uses `pwsh.exe`
(`README.md:66` lists it), and `docs/rdd.md` calls the regression protection
"Every eval" although it also protects `regressions/package.blood`.

## Commands and environment

- `blood build tools.main -o target/tools/ezt.exe`: exit 0.
- `ezt check all` on the branch: exit 0, ten gates OK (expected test notes only).
- `just check-all` clean: exit 0; injected formal failure: exit 1.
- `blood test tools`: passes (gate/allowlist/gateway/integration tests).
- Integration fixtures: good and all refusal cases as recorded above.
- Windows 11 x64, Blood 0.0.23, just 1.60.0, PowerShell 7; review date
  2026-12-26. Scratch harness and repositories removed after the checks.

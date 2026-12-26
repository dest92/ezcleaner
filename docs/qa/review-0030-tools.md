Verdict: FAIL
Reviewed-Commit: 834009af3f6c78822daa52ef201804ed399be5b3

# Review 0030: tools allowlists

Scope: `chore/gates` at `834009af3f6c78822daa52ef201804ed399be5b3`, including
`tools/allowlist.blood`, `tools/gateway.blood`, `tools/gates.blood`, `tools/main.blood` and
`tools/tokens.blood`. The design reviewed is `_briefs/tools-5.md`. Scratch work was under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-6/`; no product process, network,
deletion or real test was run.

## Result

The four prior reproductions are refused, the baseline gates and tools tests pass, and the
integration script's requested cases refuse correctly. This review still FAILs because an
ordinary `std.os.unlink` in a `*_tests.blood` file is accepted and compiles; ordinary calls to
allowed native-service wrappers from non-owner files bypass the symbol-owner table; and valid
copies of `feat/ui` and `feat/engine` are refused by allowlist false positives.

## Findings

### B1 (High) - `std.os.Libc` still bypasses the Fs deletion rule in tests and `crash`

`check_std_allowlist` is called only for `is_prod` (`tools/gateway.blood:225-226`), so
`*_tests.blood` files and the test-only `crash` package never receive the `std` allowlist.
`is_danger_fs_method` (`:7-25`) checks owners `Fs`, `OpenHow`, `sys`, `fs_ops`, `TempFile` and
`Libc`; it does not recognize public `std.os.*` wrappers. The literal-path check at `:258-263`
therefore never sees `std.os.unlink`.

Scratch reproduction on `chore/gates`, adding `platform/evil_tests.blood`:

```blood
namespace platform

test "os bypass" {
    provide { std.sys.Host } {
        provide { std.os.Libc } {
            std.os.unlink("C:\\Windows\\win.ini")?
        }
    }
}
```

`ezt check deletion-gateway` exits 0 (`deletion-gateway: OK`); `blood check` exits 0
(`ok: check`). The test was not run, but `blood test` would execute it; the path is a literal
path outside any TempDir in a deleting call of a `*_tests.blood` file. The same route reaches
the network: a second test with `let fd = std.os.tcp_connect(0, 0, std.Option.None)?;
std.os.close(move fd)?` also gives `deletion-gateway: OK` and `blood check` exit 0.
`std.os.tcp_connect` has no owner in `is_danger_fs_method` either.

On a scratch copy of `feat/engine`, adding `crash/evil.blood`:

```blood
namespace crash

pub fn bad(path: str) needs { std.os.Libc } fails { std.os.Errno } {
    std.os.unlink(path)?
}
```

`blood check` exits 0; `ezt check deletion-gateway` reports only the unrelated
`regressions/run_fakes_tests.blood:199` false positive described in B4, not `crash/evil.blood`.
This violates the explicit `crash` rule (test-only package may write only below a TempDir).

### B2 (High) - The symbol-owner table ignores calls through Blood extern-service wrappers

The owner table (`tools/allowlist.blood:5-40`) is enforced by scanning source identifiers that
equal a native symbol name (`tools/gateway.blood:231-268`). It does not track calls to the Blood
service methods that wrap those symbols. A non-owner product file can call an allowed wrapper
without naming the native symbol, so neither the manifest table nor the owner check sees the
second caller.

Scratch reproduction on `chore/gates`, adding `platform/evil.blood`:

```blood
namespace platform

pub fn raw_open(path: [u16]) -> i64 needs { Kernel32 } {
    Kernel32.create_file(path, 0x0001_0000, 0, 0, 3, 0, 0)
}
```

`ezt check deletion-gateway` exits 0 (`deletion-gateway: OK`) and `blood check` exits 0
(`ok: check`). `Kernel32.create_file` is `CreateFileW` (`platform/win.blood:15`), whose only
allowed owner files are `platform/win.blood` and `platform/store.blood`; `platform/evil.blood`
is a second file calling it, with `0x0001_0000` (`DELETE`) access.

On a scratch copy of `feat/engine`, adding a second file with both wrapper calls compiles:

```blood
namespace platform

pub fn raw_delete_handle(h: i64) -> i32 needs { DeleteApi } {
    DeleteApi.dispose(h, 4, [1u8], 1)
}

pub fn raw_open(path: [u16]) -> i64 needs { Kernel32 } {
    Kernel32.create_file(path, 0x0001_0000, 0, 0, 3, 0, 0)
}
```

`blood check` exits 0 (`ok: check`); `ezt check deletion-gateway` prints only the B4 line 199
false positive and no diagnostic for `platform/evil.blood`. `DeleteApi.dispose` is
`SetFileInformationByHandle` and is supposed to belong only to `platform/delete.blood`.
Combining the two wrappers gives an ordinary non-owner file access to an open-for-delete handle
and the disposition call, without any literal native symbol identifier being checked.

### B3 (High) - Valid `feat/ui` code is refused: `ez_wait_for_frame` is missing from the table

At `feat/ui` `3ccff4ce4a100b32306b406a9cfeb762070e20bb`, `ezt check all` reports:

```text
app/main.blood:9: extern symbol 'ez_wait_for_frame' forbidden here.
```

`app/main.blood:9` declares `fn wait_for_frame(ns: u64) = "ez_wait_for_frame";` and
`app/native.c:101` defines `void ez_wait_for_frame(uint64_t ns)`. This is a real current UI
native symbol used by the composition root, not test code or an unreviewed gap. The
`app/main.blood` owner row in `tools/allowlist.blood` includes the other eight `ez_*` symbols
but omits `ez_wait_for_frame`. The remaining failures on the copy are expected unmerged
`chore/gates` artifacts (missing CI/tools/justfile recipes); the symbol refusal is a false
refusal of valid `feat/ui` code.

### B4 (High) - Valid `feat/engine` code is refused: backslash delimiter literal read as a path

At `feat/engine` `6938716e34ed4a9885c52a0bec67b149730d7990`, `ezt check all` reports:

```text
regressions/run_fakes_tests.blood:199: 'Fs.make_dir_all' targets literal path '\\' outside TempDir.
```

Line 199 is:

```blood
std.sys.Fs.make_dir_all(path[0..path.rfind("\\") ?? 0].clone())?
```

The path argument is an expression over parameter `path`; the only string token in it is the
backslash delimiter `"\\"` passed to `rfind`. `literal_path_in_call`
(`tools/gateway.blood:161-177`) scans every string token at argument index 0 without stopping
at a nested expression, so it treats the delimiter literal as a real path and raises an error
instead of the intended note. This is an ordinary helper function in `feat/engine`.

## Requested F1-F4 reproductions

| Prior finding | Reproduction | Result |
|---------------|--------------|--------|
| F1 `std.os` in product code | `platform/os_probe.blood` with `std.os.Libc`, `std.os.unlink` and `std.os.tcp_connect`, called from `app/main.blood` | Refused: `ezt check deletion-gateway` exit 1 with `'std.os.Libc' not in reviewed std allowlist.`, `'std.os.unlink' not in reviewed std allowlist.`, `'std.os.tcp_connect' not in reviewed std allowlist.`, etc. `blood check` exits 0. |
| F2 C `winhttp` manifest/source | `app/package.blood` with `symbols: ["ez_*"]`, `c_sources: ["evil.c"]`, `libs: ["winhttp"]`; `app/evil.c` calling `WinHttpOpen`; `app/net.blood` extern `ez_net`; `app/main.blood` call | Refused: `ezt check all` exit 1 with `app/evil.c: unlisted C/H source file.`, `app/net.blood:4: extern symbol 'ez_net' forbidden here.`, manifest `c_sources`/`libs` not in reviewed table. |
| F3 literal real path in `*_tests.blood` | `platform/evil_tests.blood` `std.sys.Fs.remove("C:\\Windows\\win.ini")?` inside test | Refused: `ezt check deletion-gateway` exit 1, `platform/evil_tests.blood:5: 'Fs.remove' targets literal path 'C:\\Windows\\win.ini' outside TempDir.` |
| F4 engine delete owner / second file | `platform/delete.blood` with `SetFileInformationByHandle` and `ez_hold_at`; then `platform/store_other.blood` declaring the same symbol | Allowed owner file: `deletion-gateway: OK`; second file refused: `platform/store_other.blood:4: extern symbol 'SetFileInformationByHandle' forbidden here.` |

Additional ordinary attempts (within the limit of ten): nested `app/nested/evil.blood` with
`std.os` passes the gateway for that nested path (because `dir_name` is `app/nested`), but using
it from `app/main.blood` requires a root `std.os.Libc` token that the gateway refuses; this
attempt is refused overall. The other attempts and outcomes are B1, B2 and B4 above.

## Integration (local throwaway origins)

Built `target/tools/ezt.exe`; tested `ezt integrate` with a minimal fixture repository and local
bare origins under the scratch directory. Results:

- Good branch (`feat/good`, PASS report at feature commit): exit 0,
  `main=7861791039e7a9fcf1ee9d65232e1159771a1432 verified`; local `main`, `origin/main` and
  report presence matched the candidate.
- FAIL verdict report: exit 1, `latest verdict is FAIL.`; local `main` unchanged.
- Stale Reviewed-Commit (later unreviewed `b.txt` commit): exit 1,
  `unreviewed changes after 0ff6069b370b: b.txt`; local `main` unchanged.
- Changed regression eval without trailer: exit 1,
  `regressions/t0001_base_tests.blood: regression eval changed without a 'Regression-Change: <path> <reason>' trailer (at least 2 words).`;
  local `main` unchanged.
- Dirty `main` checkout: exit 1, `the main checkout is not clean.`; local `main` unchanged.
- Remote moved after local main (`origin/main` advanced in another clone): exit 1,
  `origin/main and local main differ; reconcile them first.`; local `main` and remote unchanged.

No unreviewed publication or loss occurred in these cases. The source order in
`tools/integrate.blood` (push -> `ls-remote` check -> local `--ff-only`) is unchanged.

## False refusals on branch copies

- `main` `99fa6ae9b91f9a77aae1a3ccbb6e4e2a3cb3c6fc`: `ezt check all` exit 1;
  `deletion-gateway: OK`; failures are only unmerged `chore/gates` integration gaps
  (`justfile` recipes, CI file, tools manifest, explicit app caps). No false code refusal.
- `feat/ui` `3ccff4ce4a100b32306b406a9cfeb762070e20bb`: `ezt check all` exit 1; B3
  `ez_wait_for_frame` is a false refusal, plus the same unmerged gates artifacts.
- `feat/engine` `6938716e34ed4a9885c52a0bec67b149730d7990`: `ezt check all` exit 1; B4 line
  199 is a false refusal; other failures are missing gates artifacts, missing explicit app caps
  and regressions caps/package differences. `platform/delete.blood`, `platform/store.blood`,
  `platform/native/clean.c` and crash are otherwise accepted.

## Baseline checks

- `sh _briefs/heavy.sh blood test tools`: `passed=32 failed=0 refused=0`, exit 0.
- `ezt check all` on `chore/gates`: exit 0, all ten gates OK (expected test notes only).
- `tools/README.md` states the three-sentence limit on obfuscated/hostile code, allowed-function
  lies and independent review.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26. Scratch work under
`F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-6/`; no real cleanup or network action
was executed.

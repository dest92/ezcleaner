---
name: blood-testing
description: Use when writing or running tests in this repo - TDD red step, anything touching the file system or clock (MemFs, TempDir, Clock.Test), property tests, or adding a regression eval under regressions/ for a bug or review finding.
---

# Testing

Verified: [examples/layers_tests.blood](examples/layers_tests.blood) and the `verify.property` snippet passed with Blood 0.0.23 in a scratch workspace outside the repo (2026-12-26).

Docs: `blood guide testing`. Process: [RDD](../../../docs/rdd.md).

**Delete only inside `MemFs`, a `TempDir` the test created, or a fixture under `target/`.** Never point a test at a user or system folder.

## Files and running

- `test "name" { assert .. }` in `*_tests.blood`, same namespace (sees `priv fn`). `?` works in tests.
- `blood test`, `blood test platform`, `-k TEXT`, `--list`. No match exits **2**.
- `blood test` checks only what it reaches. Run `blood check` and `blood lint` before handoff; `just check-all` runs all gates.
- `@target(os: "windows")` for Windows-only tests.

## MemFs (default for file system tests)

```blood
provide { std.sys.MemFs } {
    std.sys.Fs.make_dir_all("/root/sub")?
    std.sys.Fs.write("/root/sub/a.tmp", b"abc")?
    ..
    std.sys.Fs.symlink("/keep", "/root/link")?
    assert std.sys.Fs.lstat("/root/link")?.kind is .Symlink
    assert std.sys.Fs.lstat("/root/sub/a.tmp")?.len == 3
    std.sys.Fs.remove_tree("/root")?
    assert std.sys.Fs.read_text("/keep/doc.txt")? == "mine"
}
```

`remove_tree` removes a link, not its target. `lstat` doesn't follow links.

## TempDir (real disk; needs `.Fs .Env`)

```blood
provide { std.sys.Host } {
    let t = std.r#test.TempDir.with_prefix("ezc")?
    defer std.r#test.TempDir.close_quiet(move t)
    let p = t.join("a.txt")?
    std.sys.write_text(p, "x")?
}
```

`TempDir` is `linear`: always `defer` the close. `std.test.TempDir` and `std.r#test.TempDir` are the same. `provide { std.sys.Env, std.sys.Fs }` is refused: those are services, not layers.

## Clock

```blood
provide { std.sys.Clock.Test } {
    let start = std.sys.Clock.now()
    std.sys.Clock.Test.advance(std.time.millis(5))
    assert std.sys.Clock.now() > start
}
```

Others: `std.sys.Clock.Fixed`, `std.sys.Stdio.Null`. Needs `.Clock`.

## Property tests

Built in, no dependency:

```blood
priv fn half(n: u64) -> u64 { n / 2 }

test "property by seed: half never exceeds input" (seed: u64) {
    assert half(seed) <= seed
}

test "property by tape: any value" (seed: u64, mut t: std.Tape) {
    let n = t.pick(1_000_000)
    assert half(n) * 2 <= n
}
```

The seed form runs seeds 0 to 7. The tape form prints a `--replay` token on failure and shrinks. For more trials use `pkg/verify` (`test_deps: [Dep { name: "verify", source: .Blood }]`, then `blood pkg lock`):

```blood
test "verify: property over drawn values" {
    verify.property(seed: 494, trials: 200) { mut t =>
        let n = t.pick(1_000_000)
        half(n) <= n
    }
}
```

## Regressions

- Every bug and review or QA finding: `regressions/t<4 digits>_<slug>_tests.blood`, `namespace regressions.t<4 digits>`, test name starting `t<id> ...`, a `///` line saying what broke. Model: `regressions/t0000_links_are_detected_tests.blood`.
- Commit it failing first, then the fix. It must be deterministic (no real clock, network or disk state).
- The package is `caps: []` with `test_caps`/`test_deps`; a new package under test goes in `test_deps` with its caps.
- Changing or deleting an existing eval needs the commit trailer `Regression-Change: <path> <reason>`, or integration refuses.

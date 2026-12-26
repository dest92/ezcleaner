---
name: blood-conventions
description: Use before designing, writing, refactoring or renaming any Blood code in ezcleaner (core, platform, app, regressions), when choosing a type, error, service, cap, name or public API, and once more on your own diff before handing it off. House rules with compiled good and bad pairs.
---

# Writing ezcleaner code

Rules: [conventions](../../../docs/conventions.md). What to avoid: [antipatterns](../../../docs/antipatterns.md). Syntax and compiler errors: [blood-lang](../blood-lang/SKILL.md). This page has the mistakes that pass `blood check` and `blood lint`.

## Before writing

1. Which package? Decision: `core`. Observation or change of the system: `platform`. Display: `app`.
2. What is the answer when the check fails? If it is not "skip", stop and reread the spec.
3. Does it exist? `blood map --sig 'core.*' 'platform.*'`, then `blood map --sig 'std.sys.Fs.*'`.

## Pairs

Every pair compiles in 0.0.23 without a lint finding, including the bad half.

**A failed check is not a "no".** With `bad_check`, a file that cannot be read becomes deletable.

```blood
pub fn bad_check(path: str) -> bool needs { std.sys.Fs } { !(is_link(path) ?? false) }

pub fn check(path: str) -> Option<core.Why> needs { std.sys.Fs } {
    try {
        if is_link(path)? { .Some(.Link) } else { .None }
    } catch {
        std.sys.IoError { .. } => .Some(.Unreadable)
    }
}
```

**Only confirmed evidence reaches a mutation, and one failure must not hide earlier outcomes.** With `bad_clean`, any caller can pass `/outside` through `UncheckedBin` and the first error drops the list.

```blood
pub struct Target { priv path: str }
pub struct Confirmed { priv targets: Vec<Target> }

pub fn bad_clean(rows: Vec<core.Row>) needs { UncheckedBin } fails { std.sys.IoError } {
    for r in rows { UncheckedBin.dispose(r.path)? }
}

pub fn clean(move c: Confirmed) -> Vec<core.Outcome> needs { Bin } {
    [dispose_one(t) for t in c.targets]
}
priv fn dispose_one(t: Target) -> core.Outcome needs { Bin } {
    try { Bin.dispose(t)?; .Requested } catch { std.sys.IoError { kind, .. } => .Failed { kind } }
}
```

Real `platform` wraps the verified handle inside `Target`; outside callers get `privacy_violation` on `Target { .. }` or `Confirmed { .. }`. `Bin` declares only `fn dispose(t: Target) fails { std.sys.IoError }`.

**Illegal states do not compile.** `Bad` allows a row that is deleted, unchecked and in error.

```blood
pub struct Bad { pub path: str, pub checked: bool, pub deleted: bool, pub error: str }

@derive(Copy, Eq, Show) pub enum Why { Link, Unreadable, TooNew }
@derive(Copy, Eq) pub enum Outcome { Requested, Skipped { why: Why }, Failed { kind: std.sys.IoKind } }
```

**Numbers from disk are hostile.** `bad_age` traps on a file dated in the future, and a trap skips every `defer`.

```blood
pub fn bad_age(now_s: u64, modified_s: u64) -> u64 { now_s - modified_s }

pub fn old_enough(now_s: u64, modified_s: u64, min_s: u64) -> bool {
    modified_s <= now_s && now_s - modified_s >= min_s
}
```

**`get` clones, and unchecked sums trap.** On three heap paths `bad_total` allocates three times; `total` allocates zero times and checks overflow.

```blood
pub fn bad_total(rows: Vec<Row>) -> u64 {
    let sum: u64 = 0
    for i in 0..rows.len() { sum += (rows.get(i) ?? Row { path: "", bytes: 0 }).bytes }
    sum
}
pub fn total(rows: Vec<Row>) -> Option<u64> {
    let sum: u64 = 0
    for r in rows {
        if r.bytes > std.u64.MAX - sum { return .None }
        sum += r.bytes
    }
    .Some(sum)
}
```

**Prove that nothing else was deleted.** Assert the recorded calls, not only the result.

```blood
layer Bin.Spy(log: view std.sync.Mutex<Vec<str>>, fail_path: str): Bin {
    fn dispose(t: Target) fails { std.sys.IoError } {
        log.with { mut v => v.push(t.path.clone()) }
        if t.path == fail_path { fail std.sys.IoError { path: "", kind: .Denied } }
    }
}
// in the test: provide { Bin.Spy(log, "/b") } { clean(move confirmed) }
// assert outcomes == [core.Outcome.Requested, core.Outcome.Failed { kind: .Denied }, core.Outcome.Requested]
// assert std.sync.Mutex.into_inner(move log) == ["/a", "/b", "/c"]
```

A layer that holds `view std.sync.Atomic<u64>` passes `blood check` and is refused by `blood test` (`invalid_bir`): use the `Mutex`.

## Before handing off

- `blood map --sig '<package>.*'`: every name listed is meant to be public, because an unmarked item is exported.
- `blood map --smells <package>`: no wrapper, no export without a production caller that you cannot justify.
- Read your diff against the "Generated-code smells" table. Delete before you explain.
- Remove each new guard once and see its test fail. The reviewer will do the same.

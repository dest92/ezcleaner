# Conventions

Hard limits live in [AGENTS.md](../AGENTS.md), the process in [RDD](rdd.md), boundaries in `docs/architecture.md` and deletion rules in [safety.md](safety.md). v1 forbids all elevation, Windows-managed handlers and Recycle Bin actions, with no exceptions ([advanced.md](advanced.md) is not approved). This file says how code is shaped inside them. Violations to look for are in [antipatterns](antipatterns.md). Statements about Blood were checked with 0.0.23 on Windows.

## Names

Follow `blood guide naming` and `blood guide style`. On top of them:

- One word per step of the product flow, in code, UI and docs: **scan**, **preview**, **skip**, **clean**, **restore**. No synonyms such as purge, wipe or ignore.
- The package is part of the name: `core.eligible`, not `core.is_core_eligible`. No `Manager`, `Helper`, `Util`, `Impl` or `Service` in a name.
- A number carries its unit: `age_s`, `bytes`, `timeout_ms`. Prefer `std.time.Duration` where an API takes it.
- Name a final predicate so that `true` is the permissive answer (`eligible`), and return `false` on every doubt.

## Packages and files

- Every `package.blood` declares `caps`. A missing `caps` means **all**. List only what the package's own code uses today.
- `app` is `caps: []` until a feature needs one: the window builds and links without any.
- `caps: []` alone does not make `core` pure: a function there may still write `needs { std.sys.Fs }`, or call direct host intrinsics (`std.perf.now_ns`, `dbg`). So production `core` has no `needs` row, ambient inputs or observable effects, intrinsics included. Pass time, sizes and facts as arguments.
- Start with `<package>/<package>.blood`. Add a file when a second, separately testable responsibility appears or the size limit forces it, and name it after that responsibility. All files of a package share its namespace; folders add nothing until three files share a prefix.
- A new package needs its own `caps` boundary. Otherwise it is a file.

## Public API

- Write `pub` or `priv` on every function, type, service and layer, and on every field of a `pub` struct. An unmarked item is exported. Tests in the same namespace still reach `priv` functions.
- Something is `pub` only if another package calls it, or a regression must reach it. Review the whole surface with `blood map --sig 'platform.*'`; `blood map --smells platform` lists exports without production callers.
- Never export a function that deletes or writes given a bare path. Exported mutations take evidence that only `platform` can construct.

## Design principles, as decisions

| Principle | Here it means |
| --- | --- |
| Single responsibility | `core` decides, `platform` observes and acts, `app` shows. A function that both decides and deletes is split so that the decision has a test without a file system. |
| Open/closed | A closed set (category, reason, state) is an enum matched by name, without `_`, so a new variant fails to compile everywhere it matters. A new cleaning rule adds data and a match arm, never a flag on an existing rule. |
| Substitution | Fakes keep the contract of the real layer, including its failures. A fake that cannot fail needs a sibling that does. |
| Interface segregation | A `service` lists only the operations its callers use. `needs` names the narrowest service, never `std.sys.Host`. |
| Dependency inversion | A port is a `service` declared by the package that defines the contract; layers implement it, and only `main` and tests `provide` it. `caps` and `deps` enforce the direction, so a refusal is a design error, not a manifest to widen. |
| DRY | One place for each safety rule, threshold and user-visible message. If changing one copy and not the other could delete something, unify now. |
| Duplication is better | When two blocks look alike but change for different reasons (two cleaners' roots, two settings' restore steps), or there are fewer than three uses. Similar shape is not shared knowledge. Single-source safety rules (DRY) always take precedence. |
| KISS | Function, then struct, then service, then package: stop at the first that works. A service exists only when tests need a second layer that `MemFs` or `Clock.Test` does not already provide. |
| YAGNI | No parameter, variant, option, cap or export without a caller in the same branch. |

## Types

- One enum instead of two booleans whose combinations are not all legal, and instead of a `str` category. The reason of a skip is a closed enum, never text.
- Absence and doubt have variants at observation. Never encode them as `0`, `""` or `false` before the final predicate.
- Evidence (a checked path, a preview ticket, a saved setting) is a struct with `priv` fields and one constructor that performs the check. Blood refuses its literal outside the package and namespace (`privacy_violation`).
- Something that must be released exactly once is `linear`.
- Evidence good for one use is `linear`, or its issuer consumes it and refuses the second use. Do not add `@derive(Copy)` only because `blood lint` suggests it (`unmarked_copy`).

## Errors

- **Skip is a result, not an error.** Work on many items returns one outcome per item. `fails` is for "nothing was done" or "the whole operation cannot continue".
- A failed safety check never becomes a value through `??`. Lint reports `catch { _ => .. }` and a discarded `try`, but **not** `??`.
- `catch` names the error type. Keep `IoError` with its `path` and `kind` up to where it is shown; `app` turns outcomes into text in one function with a match that has no `_`.
- Expected `IoKind`s are listed by name. `.NotFound` while cleaning means already gone; it does not mean removed by us.
- Release with `defer` on the line after acquiring. A **trap skips every `defer`**, so nothing that must be undone may depend on code that can trap.
- Values from outside (file times, sizes, counts, names, FFI results) may not reach a trap or a silent wrap: compare before `-`, bound before `v[i]` and `s[a..b]`, and range-check before `to_u32()`, which wraps without a diagnostic.

## Ownership and copies

- Parameters borrow by default. `move` only for consuming sinks (store, release or transfer, e.g. `std.sys.Fs.close_quiet(move f)`); `mut` only when the caller sees the change.
- `.clone()` is allowed where a value is stored in a new owner. Inside a loop over files, any other clone needs a measurement.
- `v.get(i)` and `m.get(k)` clone on a hit. Use `for x in v`, `v[i]` with a proven bound, `v.get_view(i)` or `m.get_view(k)`.

## Effects, threads and time

- `provide` appears in `main` and tests only.
- Keep one UTC age reference for the preview. Before each mutation, compare elapsed UTC and monotonic time within tolerance per [safety.md](safety.md#run).
- One owner per kind of state: the UI thread owns `State`, one worker does the file work, and at most one clean runs. Workers send values; they never share `State`.
- `Channel.new(0)` is unbounded. Give a capacity, and say in a comment what happens when it is full.
- Check for cancellation between items, never in the middle of one. Cancelling still reports what was already done.

## Memory budget

At most **60 MB of private bytes at idle**, window open and no input for 10 seconds, with software rendering (WARP). A spike measured 49 MB with WARP and 167 to 170 MB on the GPU. CPU use while scrolling and animating under WARP is **not measured yet**.

## Comments

- `///` on every export of `core` and `platform`: what `true` or success guarantees, and what makes it fail. Omit what the signature says.
- `//` only for a reason the code cannot show: a Windows quirk with its documentation link, an ordering that safety depends on, a rejected simpler version.
- No history, authorship, section banners, or TODO without an issue ID.

## Tests

How to write them is in the [blood-testing skill](../.claude/skills/blood-testing/SKILL.md). What they must show:

- A safety test asserts what **survived**, with its content, not only the returned value.
- Each guard has a test that fails when the guard is removed. Each threshold is tested at the limit and one step either side.
- `MemFs` is not NTFS. Example: `lstat("link/")` reports the target in `MemFs` and the link on a real junction. Any claim about links, names, sharing or attributes also needs a Windows test in a `TempDir`.
- To prove that nothing was deleted, provide a layer that records calls and assert the exact list.

## Dependencies

A new `Dep` needs a line in the spec: what it replaces, the caps it asks for and the executable size before and after. Refuse one that needs `.Net` or `.Process`. `std` first, then `source: .Blood`; anything else is a decision for the Orchestrator.

## Pending review 0004 evals

A finding about guidance, with no production code to run, is closed by a compiled example or a named gate. Evals due with the code they test (see [review 0004](qa/review-0004-conventions.md)): **v0401** (forged row/middle failure), **v0402** (no elevation or managed/Recycle Bin action in v1), **v0403** (UTC jump, S21), **v0404** (`is_link` retained), **v0405** (checked byte sum), **v0406** (`move` close sink), **v0407** (denied lookup and shared 7-day threshold), **v0408** (no `std.perf`/`dbg` in production `core`).

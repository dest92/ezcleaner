---
name: blood-lang
description: Use before writing or editing any .blood file or package.blood in this repo, and whenever `blood check`, `test`, `lint` or `build` reports an error. Covers Blood 0.0.23 syntax, ownership, effects (needs/fails/provide), caps and grants, and the diagnostics agents actually hit.
---

# Blood 0.0.23: what saves a failed compile

Verified: [examples/basics.blood](examples/basics.blood), which holds the snippets here and three inline tests, was copied unchanged into a scratch package outside the repo and passed `blood check` and `blood test` with Blood 0.0.23 on Windows (2026-12-26). The diagnostics table comes from deliberately broken scratch files.

Full docs: `%LOCALAPPDATA%\Programs\Blood\share\blood\skill\` (`SKILL.md`, `references/{language,errors,traps}.md`), `blood guide <topic>`. Signatures: `blood map --sig 'std.sys.Fs.*'`, `blood show --sig NAME`. Don't guess a name.

## Loop

`blood test` checks only the tests it picks and what they reach: a broken unreached function still passes. Finish with `blood check` and `blood lint` (or `just check-all`). A parse or load error stops at the first one, so rerun after fixing it.

## Syntax

- No imports: use full paths (`std.sys.Fs.read_text`). `namespace a.b` at the top.
- No `let mut` (locals are mutable), no `as` (`x.to_u64()`), no `/* */`, no `+` on strings (`"${a}y"`, `s.push(t)`; `$$` is a dollar).
- `.Some(x)` / `.None` / `.Ok(x)`; bare `Some(x)` is `unbound_name`.
- Stateful loop: `loop (i: u64 = 0) { if i >= n { break i } continue(i + 1) }`.
- One statement per line. `priv` hides a helper; bare items are still public.

## Ownership

Parameters are read borrows. Say `mut` or `move` at the call too:

```blood
fn bump(mut n: u64) { n += 1 }
fn keep_item(mut items: Vec<Item>, move i: Item) { items.push(move i) }
```

`v.get_view(i)` / `m.get_view(k)` borrow (`Option<view T>`); `get_cloned` clones; `v[i]` traps out of range. A borrowed value cannot be returned as an owned one: `.clone()` it. `@derive(Copy)` only if every field is copyable (no `str`/`Vec`).

## Effects and errors

Order is `fn f(x: T) -> U needs { S } fails { E }`.

```blood
pub fn clamp100(n: u64) -> u64 {
    try { checked(n)? } catch { TooBig { .. } => 100 }
}
pub fn or_zero(n: u64) -> u64 { checked(n) ?? 0 }
```

- A `catch` arm that returns `()` or `""` lints `empty_catch_swallow`. Use `??`, or handle the error.
- `needs` names services (`std.sys.Fs`), never layers. `provide { Layer } { .. }` supplies them, at a root (`main`, test).
- `provide { std.sys.Host }` wires real host services. `provide { std.sys.Fs }` (a service, not a layer) is refused as `unsupported construct: provide`.
- Your own: `pub service S { fn op(..) -> R; }` plus `pub layer S.Impl: S { fn op(..) -> R { .. } }`.

## Caps and grants (`package.blood`)

- `caps: [..]` limits the package (`.Fs .Net .Process .Env .Stdio .Tty .Clock .Random .Db .Scheduler`); `[]` is none, omitted is all. Tests add `test_caps`.
- A dependency needing a cap fails with `dependency 'x' requires capability .Fs, not granted in Dep`: add it to `Dep { name: "x", caps: [.Fs] }`, and to your own `caps`.
- `core` stays `caps: []`. Threads (`std.tasks`) use `.Scheduler`.
- Editing deps: run `blood pkg lock` and commit `package.lock`.

## Errors you will hit

| Diagnostic | Fix |
|---|---|
| `convention_mismatch`: takes argument by `mut` | write `take(mut n)` / `own(move s)` |
| `use_after_move` | use it before the `move`, or `.clone()` |
| `moved_read_param` | declare the parameter `move`, or `.clone()` |
| `cannot_mutate_immutable_borrow` | declare `mut x: T`, pass `mut x` |
| `view_escapes` (`v[0]` returned as `str`) | `v[0].clone()`, or return `view str` |
| `type_mismatch: expected view u64, found u64` | a `view` and a fallback don't mix: `m.get_cloned(k) ?? 0` |
| `aliased_loop_source` | don't mutate the vector you loop over; collect, then apply |
| `untyped_literal` | `let x: u64 = 0` |
| `type_mismatch: expected u32, found u64` | `.to_u32()` |
| `unhandled_failure` | add to `fails { .. }`, `try`/`catch`, or `??` |
| `service_wiring`: needs `std.sys.Fs` which the definition does not hold | add `needs { std.sys.Fs }`, or `provide` at the root |
| `dot_call`: no method `.first` | `v.get_view(0)`; look it up with `blood map --sig` |
| `old_syntax` / `syntax_error` for `let mut` / `as` | see Syntax |

Lint advice `unmarked_copy`: add `@derive(Copy)`. `unwired_export`: a `pub` function only tests call.

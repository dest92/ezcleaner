---
name: blood-code-review
description: Use when reviewing a diff, branch or commit of ezcleaner Blood code, checking your own change before handoff, or judging whether a review finding is real and how severe it is. Ordered passes for safety, correctness, errors, runtime, security, performance, design and tests, with commands and the evidence each finding needs.
---

# Reviewing ezcleaner code

This is the method for reading code. [qa-review-checklist](../qa-review-checklist/SKILL.md) owns acceptance, the report file and the verdict lines. Rules to cite: [conventions](../../../docs/conventions.md), [antipatterns](../../../docs/antipatterns.md), `docs/safety.md`, `docs/architecture.md`.

```sh
TIP=<full sha>; BASE=$(git merge-base main $TIP)
git diff --stat $BASE $TIP; git diff $BASE $TIP -- '*.blood'
```

To audit code that is already merged, read every file at `TIP` instead of a diff.

Review the commit, not the working tree. Run experiments on a copy in a new temporary folder (`git archive $TIP | tar -x -C <tmp>`), never in the author's worktree.

## Passes

Go in order. A confirmed **blocker in passes 1 to 3 stops the review**: report FAIL and list the passes not run. From pass 4 on, finish all of them, so that the author gets one complete list.

**1. Scope and spec.** Does every hunk serve an acceptance criterion? Is a file outside the owned list touched? Did a manifest gain a cap, dep, symbol or `allow_*`?
Run `git diff $BASE $TIP -- '*package.blood' package.lock`. Evidence: the hunk and the criterion it lacks.

**2. Deletion and data loss.** List every call that can delete, move, truncate or overwrite, then walk back to the user's confirmation. For Main engine rules, verify who proved this exact object is allowed and whether it can change between proof and act; for Advanced and the Windows-managed exception (one category and volume, required warning), check [safety.md](../../../docs/safety.md#advanced). What happens on link, unknown, unreadable, new since the preview? For settings: is the old value stored before the write?
Run the commands in the "Deleting" table of the antipatterns. Evidence: one concrete object that is lost, and the path the code takes to it.

**3. Correctness.** Try empty, one, many, duplicate; threshold and one step either side; future and zero times; a non-ASCII name; an entry that disappears midway. Does each `match` do the right thing for every variant?
Evidence: input, expected and actual result, preferably as a failing test.

**4. Errors and partial failure.** Make item 2 of 3 fail: does the user see three outcomes? Read each `??`, `catch` and `let _ =`. Is a failed check distinguishable from a negative one?
Evidence: the failing call and the wrong thing shown or done afterwards.

**5. Concurrency and runtime.** Can `draw` or `on` wait on a file, an FFI call, a lock or a full channel? What happens on cancel, on closing the window midway, on a second click? Can outside data reach a trap (`-`, `[i]`, `[a..b]`, `/`)? Is each handle released on every exit, including `?`?
Evidence: the call chain from the UI thread, or the input that traps.

**6. Security.** Names and environment are hostile: `..`, trailing dot or space, short names, `x:stream`, device names, a junction in a parent. Swap the object between check and use. For FFI: length in units or bytes, NUL, struct size asserted, return code read before the output.
Evidence: the hostile name or the interleaving, step by step. Any elevation outside the single-use Advanced helper in [safety.md](../../../docs/safety.md#advanced) (including Main, dev runs, broader scope, or forced retry) is a blocker.

**7. Performance.** Only claims with numbers, before and after, on the same machine:

| Question | On Windows with 0.0.23 |
| --- | --- |
| Allocations of a function | Difference of `std.perf.heap_allocs()` around it, or `@budget(max_heap_allocs: 0)` on a `priv` test wrapper, with paths over 23 bytes that are not literals |
| Time and peak memory of pure code | `blood bench -k NAME --save base`, then `--compare base`; a `bench_*` cannot declare `needs` |
| Calls per file | A layer that counts, over a tree of N and 2N files |
| Program start and size | `blood profile app.main`; run time and size only |
| Idle memory | Private bytes of the built app against the [budget](../../../docs/conventions.md#memory-budget) |

`blood profile` shows allocations, copies and instructions as `n/a` here, so its `--compare` cannot catch a regression in them. Without a measurement, write a question, not a finding.

**8. Design.** Is the decision in `core`, testable without a file system? Audit production `core` for `needs`, ambient inputs, or observable effects, intrinsics included (`std.perf`, `dbg`). Is each export used by another package? What can be deleted with every test still green? Run `blood map --smells <package>` and `blood map --sig '<package>.*'`.
Evidence: the caller count, or the smaller version compiled.

**9. Idiom.** Names, borrows, comprehensions, comments. Always nits, unless a written rule is broken.

**10. Tests.** On the copy, break each new guard (negate it, return the permissive answer, drop the check) and run `blood test`. Keep the signature: a mutant that does not compile proves nothing. One that survives is a finding. Is a claim about links or names tested only in `MemFs`?
Evidence: the mutation and the line `failed=0`.

## Severity

| Severity | Meaning | Verdict |
| --- | --- | --- |
| **blocker** | Can delete or change something not previewed and allowed; unapproved irreversible change or elevation ([safety.md](../../../docs/safety.md#advanced)); missing managed warning, broader scope, or forced retry; a gate or eval weakened | FAIL |
| **major** | Wrong result, hidden failure, frozen window, reachable trap, leak, unmet criterion, surviving mutant of a safety guard, or a safety rule nothing enforces | FAIL |
| **minor** | A written rule is broken without a wrong result today | FAIL until fixed |
| **nit** | Preference. Not a finding | Never causes FAIL; list at most five, apart from the findings |

Severity follows the worst **reachable** outcome in this commit. When the bad caller does not exist yet, drop one level and name that caller.

## Finding

```text
[major] platform/scan.blood:42 unreadable entry treated as deletable
Scenario: lstat fails with Denied -> `?? false` -> row enters the preview.
Fix: return .Skipped { why: .Unreadable }.
Eval: t0012 (fails at the reviewed commit)
```

`Eval` is a `regressions/` ID. A structural finding that a test cannot observe may be closed by a named gate instead: `gate: architecture`. The gate must fail on the original defect; show that run.

## Before reporting

- Reproduce it, or quote the lines of the whole chain. "Could" without an input is a question.
- Read the callers and the spec's "Out of scope": the case may be excluded earlier.
- Check `git diff`: a problem that was already on `main` is a separate issue, not a FAIL of this branch, unless the branch makes it reachable.
- Check a claim about Blood by compiling it. Do not repeat what `just check-all` already rejects.
- Merge findings with the same cause. Report "no findings" plainly, with what you tried.

## Who reviews

Assignments are in [team](../../../docs/team.md). Within them: passes 2, 5 and 6 on `platform/`, FFI or deletion policy need the Architect tier, from another model family than the author. Any reviewer tier can run 1, 3, 4 and 7 to 10 elsewhere. If a cheaper tier finds a possible blocker, it stops and hands the evidence up instead of grading it.

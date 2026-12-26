Verdict: FAIL
Reviewed-Commit: 57688994a451cd4d6b0fff5066673878b2c61798

# Re-check: conventions fixes for review 0004

Scope: changed lines since `4e44d1e00edb3e8c6b752b81ba4772421e20b370` in `.claude/skills/blood-code-review/SKILL.md`, `.claude/skills/blood-conventions/SKILL.md`, `docs/antipatterns.md` and `docs/conventions.md`. Contract checked: `docs/safety.md` on `docs/safety` at `4fecbec1fe9f7d1c5d89f5e234b14dcfe27167a1` — v1 is unelevated.

## Findings

### F1 (Major) - C02 adds exceptions the v1 safety contract does not approve, and links to a nonexistent section

Changed lines:
- `.claude/skills/blood-code-review/SKILL.md:26`, `:39`, `:65`: links to `../../../docs/safety.md#advanced`; pass 6 permits "the single-use Advanced helper"; pass 2 checks "Advanced and the Windows-managed exception (one category and volume, required warning)".
- `docs/antipatterns.md:10`: managed exception pointing to `safety.md#advanced`.

Contract evidence:
- `docs/safety.md` at `4fecbec` says v1 deletes "without elevation"; "Everything elevated or run by Windows is in advanced.md and is not approved."
- `docs/advanced.md` at `4fecbec` starts `**Not approved. Nothing here may be implemented yet.** v1 is safety.md and has no elevated code.` Recycle Bin is an unapproved candidate item there.
- Neither file is on the merged branch: after merging `origin/main` into this branch in a scratch clone, `docs/safety.md` and `docs/advanced.md` do not exist. Even on `docs/safety` at `4fecbec`, `safety.md` has no `#advanced` heading (advanced is a separate `advanced.md` with heading `# Advanced cleanup`, anchor `#advanced-cleanup`).
- The new rules describe an "Advanced helper" exception and managed exception as things to check/allow rather than explicitly blocking all elevation and Windows-managed actions under v1. That contradicts the safety contract and AGENTS.md product constraints ("No irreversible Windows changes" / reversible optimizations only). Review 0004 C02's premise of an "approved Advanced helper" is not true for v1, so the required `v0402` grading of a compliant helper cannot be satisfied.

### F2 (Major) - C03 points `S21` at a nonexistent anchor

- `docs/conventions.md:68`: `[S21](safety.md#required-evidence)`.
- On the merged branch `docs/safety.md` is absent. On `docs/safety` at `4fecbec`, `safety.md` has no `#required-evidence` heading: the clock rule is in `## Run` (elapsed UTC/monotonic check) and S21 is row 14 of `## Tests before the engine may delete outside a TempDir`.
- The clock wording itself (one UTC age reference, compare elapsed UTC and monotonic time before mutation) is close to the contract, but its normative reference is broken, so the rule points nowhere and cannot be verified through the cited section.

### F3 (Major) - C01-C08 evals are deferred, contradicting AGENTS.md and RDD

- `docs/conventions.md:96-100` adds "Pending review 0004 evals / Add `regressions/` files once production code exists to run them" and lists **v0401-v0408**.
- No `regressions/` file was added on the branch (`git diff --name-only 4e44d..HEAD` contains only the four documentation files).
- AGENTS.md Code constraints: "Every bug and every review or QA finding becomes a deterministic eval in `regressions/`, committed with its fix. See RDD." RDD Cycle step 4: "Red. Commit one failing test per acceptance criterion. A bug starts as `regressions/<id>_<slug>_tests.blood`." Review 0004 explicitly required evals for C01-C08. Deferring them contradicts both documents; the "pending" list is not a committed eval.

### F4 (Major) - Changed C01 examples cannot compile together unchanged

- Changed block A (`.claude/skills/blood-conventions/SKILL.md:36-54`) calls `Bin.dispose_path(r.path)?` in `bad` and `Bin.dispose(t)` in `dispose_one`.
- Changed spy block E (`:94-101`) declares `layer Bin.Spy(log: view std.sync.Mutex<Vec<u64>>, fail_id: u64): Bin` and implements only `fn dispose(t: Target)`.
- Reproduction in scratch package `core` (Blood 0.0.23, package `caps: []`, support `pub service Bin { fn dispose(t: Target) ...; fn dispose_path(path: str) ... }`): copying both changed blocks unchanged gives
  `blood check` exit 1:
  `layer_service_mismatch: layer is missing required op 'dispose_path' of service 'core.Bin' (core.Bin.Spy)` at `examples.blood:22:1`.
- With a `Bin` service declaring only `dispose`, the changed `bad` cannot call `dispose_path`. No single `Bin` service declaration lets both changed examples in the page compile together, contradicting the page's "Every pair compiles in 0.0.23" claim.
- Individual fragments do compile with tailored support: A+B pass `blood check`/`blood test` (clean outcomes `[Requested, Failed, Requested]` on middle failure with a test layer), E alone compiles and its support test passes. `blood lint` emits `advice lint[unmarked_copy]` for `Target` instead of zero lint output, despite "without a lint finding".

## Verified fixed / acceptable parts

- **C04**: `docs/antipatterns.md:52` now says check callers, never delete a regression-used helper, and cites `rdd.md#what-integration-verifies`; that anchor exists on the merged branch (`## What integration verifies`). No contradiction with AGENTS/RDD in the wording; the eval v0404 is still missing (F3).
- **C05**: Changed `bad`/`total` fence copied unchanged to scratch package `core`:
  - `blood check` exit 0; `blood lint` exit 0 (`0 lint findings`).
  - `blood test` with `[MAX]`, `[MAX, 1]`, `[100, 200]` -> `passed=1`; `total(MAX)==Some(MAX)`, `total(MAX,1)==None`, `total(100,200)==Some(300)`.
  - Unsafe variant (old unchecked `sum += r.bytes`) checks/lints 0 then `blood test` fails: `blood trap: integer_overflow in core:core.total` (exit 1, `failed=1`). Eval v0405 still missing.
- **C06**: `docs/conventions.md` consuming-sink rule matches `blood show --sig std.sys.Fs.close_quiet`: `pub fn std.sys.Fs.close_quiet(move fd: std.os.Fd) needs { std.sys.Fs }`. No contradiction found; v0406 missing.
- **C07**: `docs/conventions.md:12` now restricts permissive `false` to final predicates, variants at observation are allowed before the final predicate, and single-source safety rules take precedence over the three-use heuristic. No remaining contradiction found; v0407 missing.
- **C08**: `.claude/skills/blood-code-review/SKILL.md:53` now requires auditing production `core` for `needs`, ambient inputs or observable effects, including `std.perf`/`dbg`; `docs/conventions.md:16` likewise requires no needs/ambient/observable effects in production core. Consistent with AGENTS.md core purity. No changed Blood fence; v0408 missing.

## Links and merge check

- Scratch clone of `docs/conventions`, `git merge origin/main`: merge exit 0, conflict-free. `docs/safety.md`, `docs/advanced.md`, `docs/architecture.md` remain absent on merged tree.
- Changed links:
  - `rdd.md#what-integration-verifies` (antipatterns) resolves.
  - `qa/review-0004-conventions.md` (conventions) resolves.
  - Five new `safety.md#advanced` links (three in code-review skill, one in antipatterns via same line) and one `safety.md#required-evidence` link do not resolve: file absent on merged branch, and those anchors do not exist on `docs/safety` at `4fecbec`. (`#advanced` is on `docs/advanced.md` as `#advanced-cleanup`, not `safety.md`.)
- Pre-existing links in the same files to `docs/safety.md` / `docs/architecture.md` were already broken on the merged base; not introduced here.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26. Scratch work under `C:/Users/<user>/AppData/Local/Temp/ezc-conv-review/`; real worktree and repository untouched except this report.

## Evidence still pending

- Supply regression evals for v0401-v0408 or correct the AGENTS/RDD conflict.
- Correct C02/C03 links and remove the unapproved Advanced/Windows-managed exceptions, or change the safety contract first.
- Make the C01 `bad`/`Bin.Spy` example share one valid `Bin` service shape and remove the lint advice if the page claims none.

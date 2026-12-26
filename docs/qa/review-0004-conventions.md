# Review 0004 · Blood conventions

Verdict: FAIL
Reviewed-Commit: 9e620587b57ca74fa7ed2ce38ad7a0787637d9ca

Reviewed all four changed files against `AGENTS.md`, RDD, team assignments and
the safety contract at `d7e247b4642dc57fa074f5fa5f9a12273bde54bb`. All ten
passes completed. This diff changes guidance only. The unsafe examples have
no production caller yet. Eval IDs below are proposed for the fixes.

## Findings

| ID | Severity | Evidence at the reviewed commit | Required change and eval |
| --- | --- | --- | --- |
| C01 | Major | `blood-conventions/SKILL.md:34–46,85–90` recommends a public `clean(rows)`. With the supplied spy, a caller-built `Row` containing `/outside` produced `[/outside]` and `[Outcome.Removed]` without a ticket or any deletion. This contradicts `conventions.md:26` and S09/S14. | Use opaque confirmed evidence and a verified-handle operation. Report `Requested` and retain a structured failure. **v0401** must reject the invented row with zero calls and preserve three outcomes on a middle failure. |
| C02 | Major | `blood-code-review/SKILL.md:26,39,65` rejects all elevation and irreversible changes. `antipatterns.md:10` requires exact files even for Windows-managed cleanup. These reject the approved Advanced helper and one-volume Recycle Bin action even with the required warning. | Distinguish the development ban, Main, Advanced and the managed preview exception. Keep arbitrary elevation, broader scope and forced retry forbidden. **v0402** grade a compliant helper, an elevated Main and a managed action without the warning. Only the first passes. |
| C03 | Major | `conventions.md:68` permits one clock read per operation. An eight-day UTC jump after row one of a batch then goes undetected before row two, contrary to S21. | Keep one age reference for the preview. Compare elapsed UTC and monotonic time before each mutation. **v0403** inject the jump and require no second disposition. |
| C04 | Major | `antipatterns.md:52` says to delete a test-only helper and its test together. `blood map --smells platform` flagged `is_link` as `zero_prod_callers`. Regression `t0000` uses it. Replacing the body with `false` failed line 8. Removing both loses a real guard and trips `scripts/integrate.py:67–74`. | Inspect callers and preserve regression coverage. Require the RDD trailer for any intentional eval change. **v0404** apply the rule to `is_link` and retain the failing mutant. |
| C05 | Major | `blood-conventions/SKILL.md:68–80` presents unchecked `total` as the good loop. Two injected byte counts `std.u64.MAX` and `1` trapped with `integer_overflow` in `total`. `conventions.md:57` forbids this. | Check the addition or use an allocation example without arithmetic on external sizes. **v0405** cover exact maximum and one above it without trapping or wrapping. |
| C06 | Minor | `conventions.md:47,61` restricts `move` to storing a value. A function that only calls `std.sys.Fs.close_quiet(move f)` must take `move f: std.os.Fd`. A borrow failed with `moved_read_param`. | Allow consuming sinks, including release and transfer. **v0406** compile the two variants. |
| C07 | Minor | `conventions.md:12,45` requires `false` on doubt and also forbids it. Lines 37–38 both require and discourage sharing the same safety threshold at two uses. The review outcome depends on which row is applied first. | Preserve uncertainty as a reason at observation, deny at the final predicate. Give single-source safety rules precedence over the three-use heuristic. **v0407** classify a denied lookup and the seven-day threshold shared by scan and clean. |
| C08 | Minor | `conventions.md:18` and review pass 8 leave direct host intrinsics out of the purity check. In `core` with `caps: []` and no `needs`, `std.perf.now_ns()` returned a live time and `dbg(true)` printed. Both passed `blood check`. | Require an audit for ambient inputs and observable effects in production core, including intrinsics. **v0408** reject the two examples while allowing an injected time. |

## Reproduction

Windows build 26100 x64, Blood 0.0.23. Used temporary ZIP exports from
`git archive`. No real cleanup, elevation, registry writes or visible window.
The spy records strings only. Exit codes below include deliberate negative controls.

- `git diff --check` and `just check-all` returned 0 on the exact tip.
  Three Blood tests and eleven harness tests passed. No production or
  manifest changes. Both skill validators passed. Four cross-skill links
  absent from this export resolve on `main` at `f01c19a`.
- `blood check` and `blood lint` returned 0 with all six skill examples,
  supplying the missing row and service types and renaming duplicate `bad`
  functions. `blood test --engine native --show-output` passed 9/9.
  Three dynamic paths gave three allocations with `get` and zero on iteration.
  The mutex spy worked. A zero-capacity channel accepted 1,024 sends before reads.
- `blood build app.main` linked with `caps: []`. An explicitly supplied
  MemFs let a zero-capability dependency use `needs { std.sys.Fs }`.
  An unmarked function was callable across packages, a same-namespace test
  reached a private function and forging a private-field literal failed
  `blood check` with `privacy_violation` (1).
- `blood test` passed both `lstat("link/")` cases, directory in MemFs and
  symlink on a temporary NTFS junction. The child through the junction was
  a regular file. The `to_u32` probe narrowed 4 GiB + 1 to 1 without lint.
- A future-time subtraction trapped (1) and skipped the deferred marker.
  The control printed it. The atomic view layer passed check but test refused
  `invalid_bir` (2). An unreachable missing method passed test but failed
  check (1). Lint flagged silent catch, empty catch, discarded try and a
  test without assertions (1). It missed `??` and accepted a lone `?`.
- `blood bench -k sample --save base` and `--compare base` passed.
  Adding `needs` returned 1. `blood profile app.main --runs 1 --warmup 0`
  on a noninteractive entry reported wall time and stripped size, with
  unavailable instruction, allocation and copy counters.

## Scope and size

Keep the four roles of rules, search hints, examples and review procedure.
Link to the safety contract for exceptions instead of duplicating policy.
Name and style preferences belong under nits unless a specific prohibition
or measured limit applies. The 60 MB private budget agrees with ADR 0001.
Specify idle state and sampling interval before using it as a release gate.
Real WARP performance and elevated behavior were outside this review.

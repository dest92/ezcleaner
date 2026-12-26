# What can we guarantee about deletion?

Lean proves a statement about an executable model. For every initial file system,
catalog and finite command history, **each slot changed by a clean step held the
same object as a row in the displayed and confirmed scan**. Only that slot is
cleared. This covers every finite prefix of an unbounded run.

The kernel checks Lean terms. It does not check Blood, the compiler, a Windows
driver or which files a person needs. A seven-day-old Temp file can still matter.
A correct policy depends on a correct catalog and truthful observations.

## Reproduce

Run both commands from the root with Lean 4.37.1 via elan, Python 3 and Blood 0.0.23.

```powershell
python formal/check.py
just check-all
```

The first command runs `lake build` in [formal](../formal/), audits
[`#print axioms`](../formal/Audit.lean), compares regenerated vectors and runs
the scratch Blood checks. Only Lean's standard `propext`, `Classical.choice`
and `Quot.sound` are accepted. No Mathlib or proof holes. The second command
runs the separate repository gates. Neither command runs a cleaner.

## Reading the proof

- [Policy](../formal/Policy.lean) mirrors the decision core in `docs/architecture.md`.
  `policy_sound` proves route, privilege, checks, equality, confirmation and
  isolation for elevated engine work. `age_sound` covers every class, including
  the separate Managed case. `week_cutoff` in Engine uses the newest of creation,
  write and change times, in whole seconds. Future timestamps and a clock earlier than the scan fail.
- [Engine](../formal/Engine.lean) maps exact name slots to optional objects.
  Each parent hop stores a slot and expected identity. `chain_sound` constructs
  a path of verified directories ending at a live catalog ID for that kind.
  `attempt_safe` requires a non-root, unprotected, idle, single-link file or
  empty directory and equal ID, parent, kind, size, times, attributes and evidence.
  `missing_skip` and `failed_check` reject missing objects, unknown evidence,
  explicit failure and failed composite checks. Managed actions cannot erase slots.
- [Session](../formal/Session.lean) reads command lists newest first. `showRows`
  filters the proposed selection by scan. A matching `confirm` consumes the
  displayed batch before work. Each `clean` pops one row, even on a skip.
  `env` may replace the entire disk between commands, including during a batch.
  This subsumes renames, junction swaps, new siblings and same-size edits.
- `invariant` traces queued rows to a matching confirmation and an earlier
  display. `original_object` locates the saved object in that actual earlier
  disk. `delete_safe` combines approval and revalidation with the exact update.
  `unconfirmed_history` proves that without confirmation the entire final
  disk equals the result of applying only the environment updates.
- `ticket_once` makes a consumed epoch unusable across all future commands.
  Wrong tickets invalidate work too. `reset` models crash/restart, cancel,
  expiry or edit. `restart_safe` excludes queued work without a new display and
  confirmation. Epochs stand for fresh tickets, never a persisted counter.
- `round_trip` and `undo_exact` cover one reversible setting. Successful apply
  records the actual prior image. Confirmed trusted undo against the expected
  after-image returns precisely the old existence, type and bytes. Otherwise
  it refuses. This says nothing about recovering permanently deleted files.

[Examples](../formal/Examples.lean) deletes a permitted file at exactly one week
and retains its root. Kernel-checked counterexamples accept a replacement with
the same metadata if ID comparison is dropped, a two-link file if link count
is ignored twice, and an unconfirmed row if consent is forced true.

## Executable bridge

[Generate](../formal/Generate.lean) emits the [core test](../formal/vectors_tests.blood).
Each of 5 kinds × 4 ages checks `eligible` and 64 results of `allow`. Bits
0–5 encode advanced, elevated, checked, unchanged, confirmed and isolated.
Each ASCII digit is the result at that mask. No randomness or disk access in core.
After a reviewed policy change, in `formal/` use PowerShell 7 and run
`lake env lean --run Generate.lean > vectors_tests.blood`. Review the diff.

The checked-in [example](../.claude/skills/safe-testing/examples/policy.blood)
implements the proposed interface. The default check compiles this example in
a temporary package, adds test-only `pkg/verify`, and runs VM and native tests.
It also requires seven guard removals to fail the vector assertion individually.
[Two models](../.claude/skills/safe-testing/examples/models_tests.blood) exhaust
64 row states and 7 ticket states, killing five mutants. They abstract away OS calls.

For production, require `python formal/check.py --core` alongside the
default check as soon as core implements the interface. It copies core sources
without tests into a temporary package and compiles the identical tests there.
Today core only exposes `product()`, so this gate fails. Never fall back to the
example in this gate. Extend the rows and decoder with every new input variant.

## Windows assumptions and required native tests

These are test specifications, with no passing claim. Use the [fixture fence](testing.md#fixture-fence).
Each test needs a positive control and a survivor manifest. Inject unsupported
states through the native adapter. Record actual OS coverage separately.

| ID | Assumption | Named deterministic test in an owned fixture |
| --- | --- | --- |
| W01 | Root, volume, class and protection facts are correct. | `roots` maps known folders to fixture trees. Swap root IDs, inject remote, SUBST and sync overlap both ways. Reject all. |
| W02 | Exact names and relative opens bind each child to the held parent. | `names` renames a parent before open, injects short aliases and case twins, and verifies enumerated long names and IDs at each hop. |
| W03 | Reparse and recall flags are reliable before descent. | `junction` swaps each component for an internal junction. Inject offline, recall and unknown tags. Count zero child opens and reads. |
| W04 | Snapshot identity distinguishes objects across reopen. | `identity` compares two handles, renames then replaces a same-sized leaf. Inject reused ID with changed times. Require skip on any mismatch. |
| W05 | File, directory, link, pending and stream information is complete. | `shape` adds a hard link, ADS, late child and pending state separately. Truncate stream data. Require skip and no recursion. |
| W06 | Timestamps and clock conversion expose relevant changes. | `times` sets fixture times around 604800 s, rewrites equal bytes, injects future, rollback and query failure. Reject invalid or changed rows. |
| W07 | Held handles and sharing prevent conflicting access as required. | `sharing` holds a reader or writable mapping, then races rename, write and delete at barriers. Require exclusion or skip. |
| W08 | Elevated isolation lasts through disposition. | `late` uses a lower-rights fixture writer after the last check for link, ADS, attribute and parent changes. Any success blocks that elevated rule. |
| W09 | Disposition acts only on the verified handle, nonrecursively. | `dispose` records handle IDs, requests disposition, closes and checks survivors. Try read-only, denied and newly nonempty targets. No retry. |
| W10 | Journal ownership, ordering and flushes support recovery. | `torn` kills the fixture worker at each write, flush and disposition barrier. Corrupt the tail. Require unknown outcomes and no replay. |
| W11 | The ticket, UI and privilege boundary supply genuine consent. | `grant` races two consumers, expires the preview and changes SID, category or ticket across a stub helper. Only one valid request may run. |
| W12 | Setting records are authentic and conditional writes exclude races. | `restore` uses a typed fixture file store, conflicts at each barrier and corrupt records. Compare exact bytes or require refusal. Qualify each real backend separately. |
| W13 | Windows-managed scope and reported results are trustworthy. | `scope` substitutes a recording handler on fixture drives. Change category, volume and estimate. Require no invocation on drift. Real handler semantics need disposable-machine evidence. |

## Limits that survive a green run

[Handle identity](https://learn.microsoft.com/en-us/windows/win32/api/winbase/ns-winbase-file_id_info)
does not rule out [ID reuse over time](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/ns-fileapi-by_handle_file_information).
An indistinguishable replacement or a change undone before observation is invisible.
Equality covers recorded fields, never byte equality of file content.
The host must reject uncertainty and supply valid evidence for every omitted check.

The model treats final validation and removal as one step.
[Sharing is per stream](https://learn.microsoft.com/en-us/windows/win32/fileio/file-streams).
For unelevated Temp and caches a late stream or metadata change is an accepted
residual. Elevated engine rules require exclusion of lower-rights writers.
Hostile peers with equal or greater rights are outside the threat boundary.
[Disposition](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-setfileinformationbyhandle)
is a request. Report its outcome, never infer freed bytes. Managed cleanup has
category-level consent only. Its individual deletions are outside this proof.

# What is proven, tested and assumed

**Proven.** Lean checks these statements about [a small model](../formal/Model.lean) of the v1 rules, for every disk, history and row in the model:

- A cleaning step removes at most one object. That object was in a preview whose ticket was confirmed while it was live, and it still has the ID and recorded data of that preview.
- At that moment it is a file or an empty folder, with one link, all its checks known and passed, not busy, not protected and not a root. No parent is a link, protected, busy, unknown or swapped, and the parents lead to an allowlisted root.
- Its three times exist and are not in the future. In Temp all three are at least 604,800 seconds old. The clock did not go back or jump by more than a second since the scan.
- A row of the two v1 kinds is never removed by an elevated run.
- Without a confirmation, cleaning changes nothing. A used or reset ticket never loads work again. Each step takes one row off the queue, also when it skips it.
- When a Temp row was shown, every listed member of its group was at least a week old, not a link, not protected and fully checked.
- Undoing a setting restores the exact old value when the record is trusted, the user confirms and the live value is still ours. In every other case it refuses.

**Tested.** Generated vectors compare the Blood functions `eligible` and `allow` with the model for all 1,280 inputs, and `age` for 343 combinations of times around each limit. This runs on an [example](../.claude/skills/safe-testing/examples/policy.blood), and on production `core` as soon as it has `allow`. Until that line says otherwise, the product is **not** checked.

**Assumed.** That Windows reports the truth to `platform`, that `platform` fills in every fact correctly, and that Lean, the Blood compiler and the file system work. Nothing here says that a file is unimportant: a week-old Temp file can still matter to someone.

## Run it

Needs Lean 4.37.1 through elan and Blood 0.0.23. It takes about 15 seconds and never runs a cleaner.

```powershell
cd formal/gate; blood test --show-output
```

| Test | Passes only if |
| --- | --- |
| `model: proofs, axioms and vectors` | Every theorem compiles, is listed in [Audit](../formal/Audit.lean) and uses only Lean's three standard axioms. The committed [vectors](../formal/vectors_tests.blood) are current |
| `model: every weakened guard is caught twice` | For each of 41 [weakened guards](../formal/gate/mutants_tests.blood), Lean decides that a concrete [witness](../formal/Witness.lean) is false, and a general [theorem](../formal/Proofs.lean) stops compiling |
| `policy: the example agrees with the model` | The vectors pass on the VM and natively, and each of 14 weakened guards fails them |
| `core: production agrees with the model` | The same for `core`. Prints `PENDING` while `core` has no `allow` |

A witness decided false is real evidence. A theorem that stops compiling can also mean that only its proof needs work, so the gate asks for both.

After a reviewed change to the model, join `Model.lean` and `Generate.lean` without its import, run the result with `lean --run` in `formal/`, and save the output as `vectors_tests.blood`.

## Outside the model

These rules of `docs/safety.md` have no theorem. Each needs the named Blood test before the engine may delete anything outside a TempDir. None of these tests exists yet.

| Rule | What the model leaves out | Test |
| --- | --- | --- |
| S18 Temp group | It checks the listed group at the scan only. It does not prove the list is complete, nor repeat the check, test contention or skip the rest of the group when cleaning | `group` |
| S21 clock | A bad clock refuses the row. Stopping the whole run is not modelled | `times` |
| S19, S20 | Pending restarts and running owners are part of "all checks passed" | `pending`, `owners` |
| S02 to S06 | Names, volumes, links, cloud entries and streams are facts given to it. A slot is one exact name, so aliases and case twins do not exist. "Empty folder" is a label, not a listing | `roots`, `names`, `junction`, `shape` |
| S09 deletion | The last check and the deletion are one step. A change between them is an accepted risk | `identity`, `sharing`, `dispose` |
| S12, S23 journal | No journal, flush, torn record, full disk or second instance. Reset simply forgets the queue | `torn`, `full`, `second` |
| S14 ticket | Tickets are counters. Randomness, expiry, the selection and two simultaneous clicks are not modelled | `grant` |
| S22 report | What the user is told | `report` |
| S13 settings | One value at a time. Partial writes and rollback are not modelled | `restore` |
| Elevated work | The decision function keeps the inputs, but v1 has no such code and `docs/advanced.md` is not approved | none in v1 |

Showing one path twice is harmless in the model: `erased_skip` proves that the second row finds nothing.

## Windows assumptions

Each test runs in an owned [fixture](testing.md#fixture-fence), with a case that must succeed and a list of files that must survive.

| ID | Assumption | Test |
| --- | --- | --- |
| W01 | Root, volume and protection facts are correct | `roots` swaps root IDs and overlaps sync folders in both directions. Remote and SUBST cases are **fake adapter answers**: never create a drive mapping or touch the network |
| W02 | Relative opens bind each child to its pinned parent | `names` injects short names and case twins. A parent cannot be moved out while a sibling save by rename works (t0003) |
| W03 | Link and recall flags are reliable before entering | `junction` swaps each component and injects offline, recall and unknown tags. Zero opens below and zero reads |
| W04 | ID and metadata tell objects apart | `identity` replaces a file with one of the same size, and injects a reused ID with new times |
| W05 | Links, streams and children are fully reported | `shape` adds a hard link, a stream and a late child, and truncates stream data. Error 38 means "no stream" on a folder only (t0011) |
| W06 | Times and clock conversion are correct | `times` moves each of the three times around 604,800 seconds, and injects missing, future, rollback and jump |
| W07 | Exclusive opens exclude other programs | `sharing` holds a reader, a mapping and a working directory (t0020) |
| W09 | Deletion acts on the verified handle only | `dispose` records handle IDs and tries read-only, denied and newly filled targets. No retry |
| W10 | The journal survives a crash | `torn` stops the worker at each write, flush and deletion, and corrupts the tail |
| W11 | One consent starts one run | `grant` races two consumers, expires the preview and changes the selection |
| W12 | Setting records are genuine and writes are conditional | `restore` uses a fake store with conflicts and damaged records |

W08 (isolation from weaker programs) and W13 (Windows handlers) belong to `docs/advanced.md`. IDs are not reused.

## Limits that remain

- An object replaced by one with the same ID and data, or a change undone before anyone looks, is invisible. Equality never covers file content.
- The allowlist is fixed for the whole modelled run. A root redirected midway is caught only by its ID.
- Deletion is a request to Windows. The model never claims that space was freed.

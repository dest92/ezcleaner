---
name: safe-testing
description: Write or review ezcleaner tests near scan, confirmation, deletion, recovery or undo. Use for safety mutations, interleaving models and native fixture containment.
---

# Tests near deletion

## Before running

- [ ] Identify the rule, proposed mutation and named failing assertion in
  [testing](../../../docs/testing.md#mutation-gate). Save every bug or review
  finding as a deterministic [regression](../../../docs/rdd.md).
- [ ] Use `std.sys.MemFs` first. Inject time, mappings, tokens and faults.
  Never target real user or system folders, elevate or invoke a Windows cleaner.
- [ ] For native work create a fresh fixture under `target/`. Keep every link
  target, journal and canary inside. Verify the independent
  [fence](../../../docs/testing.md#fixture-fence) also covers teardown.
  Without it, record intended calls only. Never accept a caller-supplied root.
- [ ] Fake drive mappings, network paths, registry values, tokens and handlers.
  Never create, write or call the real ones.

## Assertions

- [ ] Include a permitted control and protected canaries both inside and beside
  the allowed subtree. Compare SHA-256 manifests of fixture canaries before and
  after. Count attempted dispositions, including any the fence refused.
- [ ] Assert the exact confirmed identity and unchanged snapshot on the same
  handle. Swap a parent, replace a leaf, add a sibling, hard link or stream.
  Use barriers. Any unknown, mismatch or failed check must skip.
- [ ] Try cancel, edit, expiry, rescan, wrong ticket, double click and restart.
  Fail each syscall occurrence. Crash around intent, flush and disposition.
  Require zero replay and unknown outcomes for ambiguous operations.
- [ ] For settings, fake the store. Check original absence, type and raw bytes.
  Corrupt records and race a writer. Require refusal on conflict.
- [ ] Remove the guard in scratch. Require the intended test assertion to fail.
  Restore it and rerun. A compiler error or empty test selection proves nothing.

## Compiled Blood example

Run `blood test --show-output` in `formal/gate`. This builds the Lean proofs,
checks the [generated test](../../../formal/vectors_tests.blood) and compiles
[policy.blood](examples/policy.blood) with [models_tests.blood](examples/models_tests.blood)
in a temporary `caps: []` package. Only that package gets `blood pkg add verify --test`.
The runner checks VM, native, 41 weakened model guards and 14 weakened policy
guards. The two models only show the method: they never call the product.

```blood
let sp = verify.spec<Race, Walk, Event>(Race {})
let g = sp.explore(.{})
assert g.is_exhausted()
assert g.states_len() == 64
```

Use `explore` for a complete finite graph. With `try_explore`, assert the verdict.
Pin the expected invariant when calling `verify.breaks`. Check Blood signatures
with `blood show --sig` in scratch.

The same run checks production `core` once it has `allow`, and prints `PENDING`
until then. Run `just check-all` separately. Report [proof, test and assumption](../../../docs/verification.md)
evidence separately, including unavailable native cases.

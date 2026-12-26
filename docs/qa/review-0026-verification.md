# Review 0026: Closure of review 0018 on the Lean model and Blood gate

Verdict: PASS
Reviewed-Commit: c90a2268c138de3920cb5783940cdd4a362ab2d4

Reviewed all changes since `e23170333785a3569ff7aa42d5d5ac2b7b8f0115` (excluding the merge of `main` at `dd520da`): `formal/Model.lean`, `formal/Proofs.lean`, `formal/Witness.lean`, `formal/Audit.lean`, `formal/gate/gate_tests.blood`, `formal/gate/mutants_tests.blood`, `docs/verification.md`, and `docs/testing.md`, compared against `docs/safety.md` on `main`. All F1, F2, F3, and F4 findings from review 0018 are closed, zero meaningful mutants survive, no false claims remain, and the Blood gate rejects every real broken condition tested.

## 1. F1: Gate failure-mode tests (`formal/gate`)

All runs executed via `heavy.sh` with `BLOOD_NO_VERDICT_CACHE=1` on scratch copies of `c90a226`:

| Case | Exit | Observed result |
| --- | --- | --- |
| Baseline `formal/gate` (`blood test --show-output`) | 0 | `passed=4` (88 theorems, standard axioms, vectors current, 50/50 model mutants caught twice, 14/14 example policy mutants caught, `core` `PENDING`) |
| Baseline `just check-all` | 0 | `blood check`, `blood lint`, `blood test` (3/3), `test_integrate.py` (11/11) |
| Empty `model_mutants()` (`[]`) | 1 | Caught (`"0 mutants listed, 50 expected"`) |
| Empty `policy_mutants()` (`[]`) | 1 | Caught (`"0 mutants listed, 14 expected"`) |
| `git ls-files` failure (outside a git repo) | 1 | Caught (`assert worked(list[0])` at `gate_tests.blood:243`) |
| Broken `core/policy.blood` (`allow` drops `f.confirmed`) | 1 | Caught (`passed=2 failed=2`) |
| Broken `core/entry.blood` (no `policy.blood`) | 1 | Caught (`ready = true` triggered, compilation/test failed) |
| Broken `pub fn allow (` (space before `(`) in `core/core.blood` | 1 | Caught (`code.contains("fn allow")` triggered) |
| Lean missing (`USERPROFILE`/`HOME` empty, `.elan` stripped from `PATH`) | 1 | Caught (`"cannot run lean"`) |
| Stale `formal/vectors_tests.blood` (1 row altered) | 1 | Caught (`"vector drift"`) |
| Good `feat/scan` `core/` (`f6342de`) | 0 | `passed=1` (vectors + 14/14 policy/age mutants caught) |

## 2. F2: Mutant audit (`X01`–`X14` repeated + 9 new weakenings `Z01`–`Z09`)

All 23 mutants compiled `Model.lean` cleanly (`model_ok=True`) in scratch copies and were checked against `Witness.lean` and `Proofs.lean`:

- **Review 0018 mutants (`X01`–`X14`):** All 11 non-redundant mutants (`X01`, `X02`, `X03`, `X06`, `X07`, `X08`, `X10`, `X11`, `X12`, `X13`, `X14`) are now killed by **both** `Witness.lean` (`W=Y`) and `Proofs.lean` (`P=Y`). `X04` (`r.path.kind ≠ .managed` in `clear`) is now caught by `Proofs.lean` (`Listed.unmanaged`); only the two explicitly documented redundant guards (`X05` evidence comparison in `facts`, `X09` missing parent in `free`) survive both.
- **9 new weakenings targeting changes since `e231703`:**

| ID | Weakening in `Model.lean` | `Witness` | `Proofs` | Notes |
| --- | --- | --- | --- | --- |
| `Z01` | `showRows` scans with stop clock `e` instead of start clock `k` | N | **Caught** | `Displayed` / `invariant` pins scan to start clock `k` |
| `Z02` | `showRows` checks `steady e k` (reversed order) | N | **Caught** | `bad_scan_clock` / `invariant` rejects rollback |
| `Z03` | `showRows` keeps previous `s.shown` on bad clock | N | **Caught** | `bad_scan_clock` requires `shown = none` |
| `Z04` | `showRows` keeps `s.todo` when scan clock is bad | N | **Caught** | `rescan_voids` / `invariant` requires empty queue |
| `Z05` | `candidate` skips `checked` only for `.temp` | N | **Caught** | `scan_origin` proves `Listed` for all kinds |
| `Z06` | `candidate` skips `eligible` only for `.cache` | **Caught** | **Caught** | Killed twice (`preview_age` + `scan_origin`) |
| `Z07` | `facts` uses clean-time `x.clock.age` for `.cache` only | N | **Caught** | `Safe.past` measures against `r.scanned` for all kinds |
| `Z08` | `calm` drops non-zero timestamp check for group members | N | **Caught** | `Listed.group` proves all three times `≠ 0` |
| `Z09` | `showRows` skips epoch bump when scan clock is bad | N | **Caught** | Tactic only (`shown = none`, `todo = []` still safe) |

- **Substance check of the new theorems (`Proofs.lean`):** None merely repeats its definition:
  - `scan_origin` (`Proofs.lean:264`) unpacks `checked`, `clear`, `chain`, `folder`, `eligible`, `age`, and `calm` into plain-field properties in `Listed` (including non-zero group timestamps).
  - `bad_scan_clock` (`Proofs.lean:301`) states `¬ InStep k e → shown = none` in plain arithmetic inequalities rather than reusing `steady`.
  - `managed_isolation` (`Proofs.lean:309`) proves behavioral independence of `allow` on `isolated` for `.managed`.
  - `rescan_voids` (`Proofs.lean:469`, via `idle_queue`) proves that after any `.showRows` and arbitrary unconfirmed history, `.clean` is a no-op (not merely `todo = []`).
  - `Safe.past` and `Safe.week` (`Proofs.lean:105-108`) enforce scan-start UTC (`r.scanned.utc / 1000`) independently of `x.clock`.

## 3. F3 & F4: Document parity with `docs/safety.md` on `main`

- `docs/verification.md` and `docs/testing.md` match `docs/safety.md` on `main`: `W07` accurately states exclusive opens exclude readers, working directories, running programs, and loaded DLLs (`t0027`) while a closed read-only mapping is an accepted risk; `S21`/`W06` cover scan-start UTC reuse and the end-of-scan clock check (`t0028`); `S11` is in "Outside the model"; `S03` (`t0029`), `S05` (`PINNED`/`UNPINNED` + post-scan swap), `S09` (`t0026`), `S13`/`W12` (checksum + record-file checks), `S18` (read-only dirs + `t0027`), and `S19` (`..`, new name in group, thumbnails) are all represented.
- `erased_skip` (`docs/verification.md:57`) is properly qualified against intervening environment replacement, and the redundant guards (`docs/verification.md:59`) are honestly documented (note below on `clear`/`managed`).

## Notes (non-blocking)

1. `gate_tests.blood:249` checks `code.contains("fn allow") || code.contains("fn age(")`. A synthetic test with `pub fn age (` (a space before `(`) in `core/core.blood` without `core/entry.blood` or `core/policy.blood` printed `PENDING` (`exit=0`). Dropping `(` to match `"fn age"` (or checking `"fn age "` too) would remove that synthetic asymmetry, though real Blood code lives in `core/entry.blood` and uses `fn age(`.
2. `docs/verification.md:59` still lists `managed` in `clear` as redundant ("no test can tell that they are there"), whereas `Proofs.lean:248` (`Listed.unmanaged`) now catches `X04` (only `Witness.lean` does not distinguish it).
3. `docs/testing.md:102` (S09) says "trust a swapped parent (t0026)"; in `docs/safety.md`, `t0026` is an empty target directory moved out and replaced by a junction (`t0003` is the parent move).
4. `Z01`–`Z05`, `Z07`, and `Z08` are caught by `Proofs.lean` (`P=Y`) without a corresponding `Witness.lean` test (`W=N`); adding a witness with `start ≠ stop` and a `.temp` `preview_checks` case would cover them twice as well.

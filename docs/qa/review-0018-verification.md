# Review 0018: Re-review of rewritten Lean model and Blood gate

Verdict: FAIL
Reviewed-Commit: e23170333785a3569ff7aa42d5d5ac2b7b8f0115

Re-reviewed `formal/{Model,Proofs,Witness,Audit,Generate}.lean`, `formal/vectors_tests.blood`, `formal/gate/*.blood`, `docs/verification.md`, `docs/testing.md`, and `.claude/skills/safe-testing/SKILL.md` against `docs/safety.md` and `docs/architecture.md` at `docs/safety` `1ff23b869ebb02361cfd22ddf40960283d986d92` (noting also what changed since `4fecbec`). All 16 mutants from review 0007 (`M01`–`M15`, `M17`) are now genuinely killed by both a concrete `Witness.lean` counterexample and a plain-field `Proofs.lean` theorem, and `formal/gate` passes against `feat/scan`'s `core/` (`f6342de`), killing all 14 policy/age mutants `P01`–`P14`. However, the commit fails on three blockers/majors: the Blood gate can pass silently when mutants are missing or `core` has broken code; new preview and rescan guards survive all 75 theorems and 34 witnesses; and `docs/verification.md` has a false/stale claim in `W07` and drift against `docs/safety` `1ff23b86`.

## Findings

### F1 [major] `formal/gate/gate_tests.blood:128-151,175-190,228-242` — the gate passes silently when mutants are absent or `core` fails to match a fragile substring

- **Evidence (reproduced in scratch copies of `e231703`):**
  1. **No model mutants run (`B3a`):** Changing `model_mutants()` to return `[]` makes `gate.model: every weakened guard is caught twice` exit `0` and **pass silently** (no minimum-count check on `model_mutants()`).
  2. **No policy mutants run (`B3b`):** Changing `policy_mutants()` to return `[]` makes `gate.policy: the example agrees with the model` (and `core: production agrees with the model`) exit `0` and **pass silently** (no minimum-count check on `policy_mutants()`).
  3. **Broken `core` prints `PENDING` and passes (`B4b`, `B4c`):** `gate_tests.blood:235` enables production testing only when `code.contains("pub fn allow(")`. When `core/` has a broken `age` implementation without `allow` (`B4b`), or a broken `allow` written as `pub fn allow (f: Facts)` with a space before `(` (`B4c`), `gate.core: production agrees with the model` prints `PENDING: core has no 'allow' yet` and exits `0`.
  4. **Unchecked `git ls-files` status (`gate_tests.blood:230`):** `worked(list[0])` is never checked before reading `list[0].stdout`.
  5. **Disconnected from `just check-all` (`justfile`):** `just check-all` does not run `formal/gate` (so `scripts/integrate.py` does not enforce it on merge).
- **Fix:** Assert explicit minimum mutant counts in `attack_model` (`>= 41`) and `replay` (`>= 14`). Check `worked(list[0])` on `git ls-files`. Test `age` vectors whenever `core` defines `age` (independently of `allow`), detect `allow`/`age` via a robust check or explicit flag/file rather than exact `"pub fn allow("` spacing (and fail cleanly once `core` has `policy.blood` or `entry.blood` instead of falling back to `PENDING`), and wire `formal/gate` into `just check-all` (or document an explicit separate CI target if Lean is optional locally).

### F2 [major] `formal/Model.lean`, `formal/Proofs.lean`, `formal/Witness.lean` — preview safety guards and rescan queue invalidation survive all theorems and witnesses

- **Evidence (reproduced in scratch copies compiling `Model.lean` cleanly with zero syntax errors):**
  1. **`X01` (`Model.lean:171`, `candidate` drops `checked c fs r o`):** Replacing `checked c fs r o` with `true` allows `scan` to preview guarded personal files, reparse points, hard links, unknown objects, and catalog roots. **All 75 theorems (`Proofs.lean`) and all 34 witnesses (`Witness.lean`) pass** (`scan_origin` checks only `fs r.path.slot = some r.saved`, `r.scanned = k`, and Temp group members, never `checked`; `Witness.group` never tests a bad target in `scan`).
  2. **`X02` (`Model.lean:171`, `candidate` drops `eligible p.kind (k.age o.info)`):** Replacing `eligible ...` with `true` allows `scan` to preview future-timestamped `.cache` files and recent `.temp` files (when `p.group = []`). **All 75 theorems, all 34 witnesses, and all generated vectors pass with zero warnings.**
  3. **`X06` (`Model.lean:211`, `step .showRows` keeps `s.todo` instead of `[]`):** A rescan fails to clear an already-confirmed queue (violating S14: a new scan voids prior consent). **All 34 witnesses pass**, and **all 75 theorem statements in `Proofs.lean` still hold** (updating the single `by simp [step]` tactic in `invariant` to `fun r hr => (ih.queued r hr).extend _` makes the entire suite compile, because old queued rows remain `Approved` in history).
  4. **Witness-only gaps (`X03`, `X07`, `X08`, `X12`):** `X03` (`calm` missing slot → `true`), `X07` (`confirm` keeps `s.shown`), and `X08` (wrong-ticket `confirm` keeps `s.todo`) are caught by `Proofs.lean` only and survive all 34 witnesses in `Witness.lean`. `X12` (dropping `decide (f.kind = .managed)` in `allow`) survives both `Proofs.lean` and `Witness.lean` (caught only by `Generate.lean` vectors).
- **Fix:** Strengthen `scan_origin` to assert plain-field `checked` and `eligible` conditions on `r.saved` (and `o.info.created ≠ 0 ∧ o.info.written ≠ 0 ∧ o.info.changed ≠ 0` on Temp group members). Add `theorem showRows_clears_todo : (step c s (.showRows k ps)).todo = []` and a rescan witness after `.confirm` in `Witness.lean`. Add concrete `Witness.lean` cases for `X01`, `X02`, `X03`, `X06`, `X07`, `X08`, and `X12`, and add them to `formal/gate/mutants_tests.blood`.

### F3 [major] `docs/verification.md`, `docs/testing.md`, `formal/Model.lean` — stale/false `W07` claim, missing `S11` in "Outside the model", and drift against `docs/safety` `1ff23b86`

- **Evidence:**
  1. **Stale/false claim in `W07` (`docs/verification.md:62`):** States *"Exclusive opens exclude other programs | `sharing` holds a reader, a mapping and a working directory (t0020)"*. In `docs/safety` `1ff23b86` (`docs/architecture.md:106` and `docs/safety.md`, Accepted risks), a **read-only mapping with handle closed** is explicitly **not** excluded by exclusive opens (disposition fails with 5, accepted risk for its group), whereas a **running `.exe` or loaded `.dll`** requires `FILE_WRITE_DATA | DELETE` (`t0027`). Furthermore, `t0020` already belongs to `feat/scan`'s `t0020_lineage_reaches_volume_root_tests.blood`.
  2. **Clock-at-scan-start and mid-scan step (`docs/safety.md` `1ff23b86`, Scan → Clock & S21 `t0028`):** `1ff23b86` specifies that one UTC sample taken at the start of the scan governs every age check (also when repeated in `Run`), and that a clock check at the end of the scan withholds the ticket on drift (`t0028`). `Model.lean:155` instead computes `x.clock.age o.info` from the clean-time clock `x.clock`, and `showRows` has no start/end clock check; neither `docs/verification.md` (`S21`, `W06`) nor `docs/testing.md` (`S21`) mentions `t0028` or scan-start UTC reuse.
  3. **Other `1ff23b86` additions absent from `docs/verification.md` / `docs/testing.md`:** read-only directories (`S18`), `PINNED` and `UNPINNED` cloud attributes plus post-scan swap (`S05`/`W03`), empty directory moved out with restored times and replaced by a junction (`S09`/`t0026`), `Documents` as a junction or SUBST into `L\Temp` (`S03`/`t0029`), pending `..` / new-name-in-group / thumbnail overlap (`S19`), and journal-grade verification of the settings store file (`S13`/`W12`).
  4. **Missing `S11` in "Outside the model" (`docs/verification.md:38-49`):** Even against `4fecbec`, S11 (busy/mapped/read-only/denied refusal without retrying) is omitted from the "Outside the model" table (only `clean_pops` is proved; real OS refusal behavior is in `W07`/`W09` and `docs/testing.md`).
- **Fix:** Update `W07` to match `1ff23b86` (`FILE_WRITE_DATA | DELETE` for running `.exe`/loaded `.dll` `t0027`, remove the false closed-mapping claim and colliding `t0020` ID), add `S11` to "Outside the model", align `Model.lean` (or explicitly document clean-time vs scan-start UTC in `S21` "Outside the model"), and add `1ff23b86` items (`t0026`–`t0029`, `PINNED`/`UNPINNED`, read-only dirs, settings-file verification) to `docs/verification.md` and `docs/testing.md`.

### F4 [minor] Redundant guards in `Model.lean` and slight overstatement of `erased_skip`

- **Evidence:**
  1. `X04` (`Model.lean:146`, `decide (r.path.kind ≠ .managed)` in `clear`), `X05` (`Model.lean:157`, `decide (o.evidence = r.saved.evidence)` in `facts`), and `X09` (`Model.lean:152`, `| none => false` in `free`) survive all 75 theorems, 34 witnesses, and vectors because each is shadowed by another guard (`age` never returns `.unused`, `clear` already checks `o.evidence = some true`, and `chain` already rejects missing parent slots). Harmless as defense-in-depth, but worth knowing they are unexercised.
  2. `docs/verification.md:50` states *"Showing one path twice is harmless in the model: `erased_skip` proves that the second row finds nothing."* That holds only if no `.env` replaces the erased slot with an identical `(id, info, evidence)` object between the two `.clean` steps.
  3. `scan_origin` (`Proofs.lean:243-249`) drops `o.info.created ≠ 0 ∧ o.info.written ≠ 0 ∧ o.info.changed ≠ 0` from its Temp group conclusion (extracting `((age_week _ _).mp q.2).2`).
- **Fix:** Qualify the `erased_skip` sentence ("assuming no environment step restores an identical object in between") and include `.1` (non-zero group timestamps) in `scan_origin`.

---

## 1. Mutant audit (16 from review 0007 + 14 new)

Ran all 30 mutants independently in scratch copies of `formal/` against `Witness.lean`, `Proofs.lean`, and `Generate.lean` (verifying `Model.lean` compiles cleanly on every new mutant):

- **Review 0007 mutants (`M01`–`M15`, `M17`):** **16 / 16 killed** by **both** `Witness.lean` (`W=Y`) and `Proofs.lean` (`P=Y`). Zero survivors from review 0007 remain.
- **14 new mutants targeting new theorems and shared definitions:**

| ID | Weakening in `Model.lean` | `Witness` | `Proofs` | Vectors | Notes |
| --- | --- | --- | --- | --- | --- |
| `X01` | `candidate` drops `checked c fs r o` | **Survived** | **Survived** | Unchanged | Scan previews guarded/reparse/root items (F2) |
| `X02` | `candidate` drops `eligible p.kind (k.age o.info)` | **Survived** | **Survived** | Unchanged | Scan previews future Cache / recent Temp (F2) |
| `X03` | `calm` maps missing group slot to `true` | **Survived** | Caught | Unchanged | No witness for missing group slot (F2) |
| `X04` | `clear` drops `r.path.kind ≠ .managed` | **Survived** | **Survived** | Unchanged | Shadowed by `age` never returning `.unused` (F4) |
| `X05` | `facts` drops `o.evidence = r.saved.evidence` | **Survived** | **Survived** | Unchanged | Shadowed by `clear` requiring `some true` (F4) |
| `X06` | `step .showRows` keeps `s.todo` instead of `[]` | **Survived** | Tactic only | Unchanged | **All 75 theorem statements survive**; rescan keeps old queue (F2) |
| `X07` | `step .confirm` keeps `s.shown` instead of `none` | **Survived** | Caught | Unchanged | Caught by `invariant`, no witness (F2) |
| `X08` | wrong-ticket `confirm` keeps `s.todo` instead of `[]` | **Survived** | Caught | Unchanged | Caught by `ticket_once`, no witness (F2) |
| `X09` | `free` maps missing parent slot to `true` | **Survived** | **Survived** | Unchanged | Shadowed by `chain` rejecting missing parent (F4) |
| `X10` | `undo` drops `trusted` | Caught | Caught | Unchanged | Killed twice |
| `X11` | `undo` drops `confirmed` | Caught | Caught | Unchanged | Killed twice |
| `X12` | `allow` drops `decide (f.kind = .managed)` | **Survived** | **Survived** | Caught | Only vectors catch Managed isolation drift (F2) |
| `X13` | `step .showRows` does not increment `epoch` | Caught | Caught | Unchanged | Killed twice |
| `X14` | `calm` drops `o.info.links = 1` | Caught | Caught | Unchanged | Killed twice |

## 2. Plain-sentence audit of the main theorems vs `docs/verification.md`

- **`policy_sound` (`Proofs.lean:7`):** If `allow f` is `true`, then all seven conjuncts written inside `allow` (`eligible`, `checked`, `unchanged`, `confirmed`, `advanced = admin`, `elevated = admin`, and `admin → kind ≠ .managed → isolated`) hold.
- **`v1_unelevated` (`Proofs.lean:16`):** If `allow f` is `true` for `.temp` or `.cache`, then `f.advanced = false` and `f.elevated = false`.
- **`age_sound` (`Proofs.lean:21`):** `eligible k a` is `true` iff `(k ∈ {.temp, .adminTemp} ∧ a = .week)` or `(k ∈ {.cache, .adminFile} ∧ a ∈ {.recent, .week})` or `(k = .managed ∧ a = .unused)`.
- **`age_week` / `age_invalid` (`Proofs.lean:27,36`):** `age now m = .week` iff all three times are non-zero and `≥ 604800` s old; `age now m = .invalid` iff any of the three is `0` or `> now`.
- **`undo_exact` / `round_trip` (`Proofs.lean:45,53`):** After a successful `applyChange live expected target ready = some (r, after)`, `ready` was true, `live = expected`, `after = target`, and `undo r current trusted confirmed` returns `.restore live` iff `current = target ∧ trusted ∧ confirmed`, and `.refuse` otherwise.
- **`chain_sound` (`Proofs.lean:72`):** Whenever `chain c fs k p hs` is `true`, `hs` links `p` step-by-step to a catalog root of kind `k`, and every hop exists in `fs` as a single-link, unguarded, verified `.dir` with matching ID.
- **`attempt_safe` + 17 refusal theorems (`Proofs.lean:121-240`):** Whenever `attempt c fs x r b` is `true`, `b = true` and `fs r.path.slot` holds an object `o` satisfying all 16 plain-field conjuncts of `Safe`, and each forbidden state forces `attempt = false`.
- **`scan_origin` (`Proofs.lean:243`):** Any row returned by `scan c fs k ps` existed at `r.path.slot` with `r.scanned = k`, and for `.temp` every listed slot in `r.path.group` existed, was verified, unguarded, non-reparse, single-link, and `≥ 604800` s old (missing non-zero explicitness and `checked`/`eligible` on `r.saved`, F2/F4).
- **`clean_pops` / `erased_skip` (`Proofs.lean:274,277`):** Each `.clean` removes the head of `s.todo` whether it deletes or skips, and `attempt` returns `false` on a freshly erased slot.
- **`delete_safe` / `original_object` (`Proofs.lean:318,336`):** Starting from `idle fs n`, any slot changed by `.clean x` belonged to an `Approved` row `r` from an earlier `.showRows`, still held a `Safe` object matching `r.saved.id`/`r.saved.info`, and is the only slot cleared.
- **`no_confirmation` / `unconfirmed_history` (`Proofs.lean:346,385`):** With no `.confirm` in `xs`, `.clean` is a no-op and the final `fs` equals `environmentOnly fs xs`.
- **`ticket_once` / `reset_safe` (`Proofs.lean:365,371`):** After confirming `s.epoch` or resetting `s`, `s.epoch` can never load `todo` again, and after `.reset` no queued work exists without a post-reset confirmation.

**Overclaims in `docs/verification.md`:** Most claims are now accurate and candid; the only overstatements/falsehoods are `W07` claiming exclusive opens exclude a closed mapping (F3), `erased_skip` stated without the no-intervening-`.env` caveat (F4), and `S11` missing from "Outside the model" (F3).

## 3. Contract match (`docs/safety` `1ff23b86`)

- `Policy` (`Kind`, `Age`, `Facts`, `eligible`, `allow`) and `age` (3 times, 604,800 s, `0` and future invalid) match `docs/safety.md` and `docs/architecture.md` at `1ff23b86`.
- Remaining gaps against `1ff23b86` (and `S11` against `4fecbec`) are listed in F3.

## 4. Gate failure-mode tests (`formal/gate`)

| Scenario tested (scratch copy) | Exit | Result |
| --- | --- | --- |
| Lean missing (`USERPROFILE`/`HOME` empty, `.elan` stripped from `PATH`) | 1 | Caught (`cannot run lean`) |
| Stale `formal/vectors_tests.blood` (1 row altered) | 1 | Caught (`vector drift`) |
| `model_mutants()` returns `[]` (`B3a`) | **0** | **PASSED SILENTLY (F1)** |
| `policy_mutants()` returns `[]` (`B3b`) | **0** | **PASSED SILENTLY (F1)** |
| `core/` has broken `allow` (`&& true`, `B4a`) | 1 | Caught (vectors + `Race` failed) |
| `core/` has broken `age`, no `allow` (`B4b`) | **0** | **Printed `PENDING` & passed (F1)** |
| `core/` has broken `pub fn allow (f: Facts)` (`B4c`) | **0** | **Printed `PENDING` & passed (F1)** |

## 5. Run against `feat/scan` `core/` (`f6342de`)

Copied `feat/scan`'s `core/` (`f6342dea5b6e8c11e87d333db9c47aa2a86232f5`) into a scratch export of `e231703` and ran `blood test --show-output -k "core: production"` in `formal/gate`:
- **Exit 0 (`passed=1 failed=0 skipped=0`):** compiled `feat/scan`'s `core/` under `caps: []`, passed all 1,280 policy vectors, all 343 age vectors, and both example models on VM and native, and caught all 14 mutants `P01`–`P14`.

## Commands run

- `cd formal/gate; $env:BLOOD_NO_VERDICT_CACHE='1'; blood test --show-output` — exit 0 (`passed=4`, 75 theorems, 41/41 model mutants caught twice, 14/14 example policy mutants caught, `core` `PENDING`).
- `just check-all` — exit 0 (`blood check`, `blood lint`, `blood test` `passed=3`, `test_integrate.py` 11/11 OK).
- Scratch `lake build` on `formal/` — exit 0 (11 jobs).
- Scratch mutant suite (30 Lean mutants) and gate failure-mode harness (`B1`–`B4c` + `feat/scan` `core/` at `f6342de`).

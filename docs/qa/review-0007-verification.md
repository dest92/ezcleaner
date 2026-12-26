# Review 0007: Lean verification model and safe-testing method

Verdict: FAIL
Reviewed-Commit: 8e0dd6e73c4b1326335814c45e369fcbf6aa06c6

Reviewed `formal/*.lean`, `formal/check.py`, `formal/vectors_tests.blood`, `docs/verification.md`, `docs/testing.md`, and `.claude/skills/safe-testing/` (including its Blood examples), and compared against `docs/architecture.md` and `docs/safety.md` on `docs/safety` (`d7e247b4642dc57fa074f5fa5f9a12273bde54bb`). All guard-weakening experiments ran on disposable scratch copies outside the worktree. Nothing was cleaned, elevated, or written to the registry.

## Findings

### F1 [major] `formal/Engine.lean` — six guard weakenings survive all proofs, axioms, vectors, and tests

Because `Clear` (`Engine.lean:77-79`) and `Folder` (`Engine.lean:49-51`) are shared `abbrev` predicates used identically in both the executable decision (`checked`, `chain`) and the postcondition (`Safe`, `Under`), weakening them weakens the implementation and the specification simultaneously. Likewise, `week_cutoff` (`Engine.lean:156-160`) characterizes only `.week`, never `.invalid`.

- **Evidence (reproduced in scratch copies of `formal/`):**
  - `M04` (`Engine.lean:47`): changing `if newest > now then .invalid` to `if newest > now then .recent` passed `lake build`, `Audit.lean` (20 reports), and `Generate.lean`. Adding a concrete witness proved that a future-timestamped `.cache` file (`created = written = changed = 999999 > now = 604800`) is **deleted** (`endState.fs 2 = none`), directly contradicting `docs/verification.md:30` ("Future timestamps and a clock earlier than the scan fail").
  - `M08` (`Engine.lean:78`): replacing `o.info.guarded = false` with `True` in `Clear` survived all gates; witness deleted a `guarded = true` file.
  - `M09` (`Engine.lean:78`): replacing `o.info.busy = false` with `True` in `Clear` survived all gates.
  - `M10` (`Engine.lean:79`): replacing `(o.info.form = .file ∨ o.info.form = .emptyDir)` with `True` in `Clear` survived all gates; witness deleted a `.reparse` leaf.
  - `M11` (`Engine.lean:79`): replacing `c o.id = none` with `True` in `Clear` survived all gates; witness deleted a catalog root (`c 20 = some .temp`).
  - `M12` (`Engine.lean:50-51`): relaxing `Folder` to `d.id = expected` survived all gates; witness traversed a `.reparse` ancestor and deleted slot `2`.
- **Fix:** Add explicit non-circular theorems (not reusing `Clear`/`Folder` opaquely) asserting `age_invalid : max m.created (max m.written m.changed) > now → age now m = .invalid` and `attempt = false` whenever the target is guarded, busy, `.reparse`, `.dir`, a catalog root, future-timestamped, or has a non-`.dir`/guarded/busy/multi-link/unverified ancestor. Add concrete negative witnesses in `Examples.lean` and list them in `Audit.lean`.

### F2 [major] `docs/testing.md`, `docs/verification.md`, `formal/` — out of sync with `docs/safety` (`d7e247b`)

The verification docs and Lean model target the pre-review-0003 contract and omit S17–S21 and key review-0003 fixes landed on `docs/safety` (`d7e247b`):

- **Missing S17–S21:** `docs/architecture.md:38,199` and `docs/safety.md` require S17 (`Windows.old` personal-folder refusal, `t0004`), S18 (whole first-level Temp subtree disqualification on a busy/recent sibling, `t0005`), S19 (`PendingFileRenameOperations` overlap and stop-on-unreadable, `t0006`), S20 (running owner process skips app cache, `t0007`), and S21 (wall vs monotonic clock drift `> 1 s`, `t0008`). `docs/testing.md:83-99` stops at S16, and `docs/verification.md:88-102` (W01–W13) omits all five.
- **Model/spec gaps vs `docs/architecture.md`:**
  - `Engine.lean:89` checks only `r.scannedAt ≤ ctx.now` (rollback), not S21 forward wall-vs-monotonic jumps, and checks files individually rather than S18 Temp subtrees.
  - `Session.lean` models a single ticket and arbitrary `List Path` with no `Choice`/`Rules` filter, no `can_clean` gate, no row deduplication (`docs/safety.md` S09 requires a unique confirmed row; duplicate `paths` entries in `scan` queue the same slot twice), and no elevated two-ticket boundary (`docs/architecture.md:89-100`: launch ticket cannot authorize privileged writes).
  - `docs/verification.md` W02/W05/W07/W08 omit the review-0003 specifics: parent move out of root while permitting sibling save (`t0003`), directory-only `FileStreamInfo` `ERROR_HANDLE_EOF (38)` (`t0011`), and user-owned file with restrictive DACL (`t0010`).
  - `Policy.lean` `undo` has no "already restored = no write" branch (`docs/safety.md:173`: `live = r.before ≠ r.after` returns `.refuse`; `r.before = r.after` returns `.restore`, i.e., a write) and collapses setting/user/scope/view into `trusted : Bool`.
- **Fix:** Add S17–S21 to `docs/testing.md`'s mutation gate and `docs/verification.md`'s Windows assumptions table (including `t0003`, `t0010`, `t0011`). Document explicitly in `docs/verification.md` which contract rules (S17–S21, two-ticket elevated boundary, row uniqueness, `Choice`/`can_clean`) are outside the Lean model, or extend the model to cover them.

### F3 [major] `formal/check.py` & `examples/models_tests.blood` — `--core` skips mutations and the Blood bridge covers only 12 lines of example code

- **Evidence:**
  - `formal/check.py:99-100` runs `if not production: mutations(pkg)`. Passing `--core` silently disables all 7 policy mutation checks on production `core`.
  - `just check-all` (the gate enforced by `scripts/integrate.py`) does not run `python formal/check.py` at all.
  - In `.claude/skills/safe-testing/examples/models_tests.blood:68-122`, `Ticket` (`double click and restart between rows`) **never calls any function in `policy.blood` or `core`**; it tests only its own inline state machine. `Race` (`models_tests.blood:1-66`) calls `allow` only for one fixed `(Temp, Week, advanced: false, elevated: false, isolated: false)` tuple while mocking all disk/ID/link/sibling checks inline. Yet `docs/testing.md:89-95` cites both tests in the Mutation Gate for S09, S12, and S14.
  - Neither `Policy.lean`'s `undo`/`applyChange` nor `Engine.lean`'s `age` (604,800 s cutoff, newest-of-3, future rejection) has any Blood vector generation or test.
- **Fix:** Run policy mutations in `--core` mode as well (targeting the copied `core` source file), clearly distinguish toy spec models in `docs/testing.md` from production conformance tests, export vectors for `age` and `undo`/`applyChange` once their Blood interfaces exist, and wire `python formal/check.py` (then `--core`) into `just check-all`.

### F4 [minor] `formal/Policy.lean` & `formal/Session.lean` — weak `round_trip` disjunction and unproved `clean` progress

- **`round_trip` (`Policy.lean:77-88`):** The right disjunct is `undo r current trusted confirmed = .refuse` without `¬ (current = target ∧ trusted ∧ confirmed)`. Verified in scratch: replacing `undo` with `def undo _ _ _ _ := .refuse` still proves `round_trip`'s exact type signature (`exact .inr rfl`); only `undo_exact` catches it.
- **`clean` popping `todo` (`Session.lean:32`):** `docs/verification.md:41` claims "Each `clean` pops one row, even on a skip", yet no theorem states it. Verified in scratch (`M14`): changing `todo := rest` to `todo := r :: rest` (retrying forever) still satisfies all 20 audited theorem statements after a one-line tactic change in `invariant`.
- **`Meta` missing timestamps (`Engine.lean:15-17`):** `created`, `written`, `changed` are `Nat`, so `0` is accepted as valid (and deleted in `Examples.lean` at `now = 604800`), whereas `docs/safety.md:101` rejects missing timestamps.
- **Fix:** Guard `round_trip`'s `.refuse` branch with `¬ (current = target ∧ trusted ∧ confirmed)` (or model `AlreadyRestored` explicitly), add `theorem clean_pops : s.todo = r :: rest → (step c s (.clean ctx)).todo = rest` to `Session.lean` and `Audit.lean`, and note in `docs/verification.md` that missing timestamps (`0`/`None`) must be rejected before calling `age`.

### F5 [minor] `docs/testing.md` & `docs/verification.md` — tighten three native-test safety ambiguities

No described test deletes a real user or system folder, and the fixture fence (`docs/testing.md:33-64`) plus `SKILL.md:13-18` explicitly forbid targeting real folders, elevating, or running real cleaners on developer machines. Three ambiguities should still be closed before native tests are implemented:

1. `docs/testing.md:23` ("Native NTFS: Run W01–W13 in a fenced fixture") conflicts with `docs/testing.md:116-118` and `SKILL.md:14` ("Never ... elevate"), because W08 (`late`) needs a weaker writer vs an elevated cleaner and W11 (`grant`) exercises elevation. State explicitly that W08/W11 use stubbed tokens/descriptors locally and run with real elevation/accounts only inside the throwaway client VM.
2. `docs/verification.md:88` (`W01`: "inject remote, SUBST") could tempt an implementer to call `DefineDosDeviceW`/`subst` or probe a UNC path on the host. State explicitly that remote/SUBST cases inject fake volume/device responses and never alter host DOS devices or touch the network.
3. `docs/testing.md:39-48` (Fence step 2) denies host Fs/FFI/elevation/cleaner imports for the *engine*, and line 60 says "one canary in the allowed tree and one beyond it". Explicitly extend the fence/stub boundary to registry writes (S13), `PendingFileRenameOperations` (S19), and managed handlers (S16) — especially under mutation testing — and specify that "beyond it" means sibling `keep/` inside the fixture TempDir under `target/`.

---

## 1. Plain-language audit of the six key theorems

| Theorem | What it really states (one plain sentence) | Does `docs/verification.md` claim more? |
| --- | --- | --- |
| `policy_sound` (`Policy.lean:32`) | Whenever `allow f` returns `true`, all seven boolean/equality conjuncts written directly inside `allow`'s own body hold for `f`. | Mostly accurate, but it is a pure Boolean-to-`Prop` unpacking of `allow` itself — it does not link `Facts` to disk or session state. |
| `delete_safe` (`Session.lean:105`) | Starting from `idle fs n`, if a `.clean ctx` step changes `s.fs slot`, then `s.todo` had a head row `r` for `slot` that came from an earlier `showRows` + matching `confirm`, `Safe c s.fs ctx r` holds on `s.fs`, and only `slot` becomes `none`. | Slightly overstated in the intro: `delete_safe` alone shows `Approved` (needing `original_object` to tie `r.saved` to the earlier disk), assumes an immutable `Catalog` across the entire run, and relies on `Clear`/`Folder` (see F1). |
| `unconfirmed_history` (`Session.lean:186`) | Starting from `idle fs n`, if a command list `xs` contains no `.confirm t` for any `t`, then the final `fs` equals either the initial `fs` or the argument of the most recent `.env` command. | Accurate for histories with *zero* `.confirm` commands; note it does not cover histories containing a rejected/wrong-ticket `.confirm`, and it holds even if `Policy.allow` always returns `true` (it depends only on `s.todo` staying `[]`). |
| `ticket_once` (`Session.lean:142`) | From any state `s`, after `.confirm s.epoch` followed by any commands `xs`, `later.epoch ≠ s.epoch` and re-issuing `.confirm s.epoch` leaves `todo = []`. | Gets uniqueness for free from sequential execution and an unbounded monotonic `Nat` counter (`epoch + 1`); real 128-bit random tickets and concurrent double-consumption (W11) are unmodeled. |
| `restart_safe` (`Session.lean:149`) | From any state `s`, after `.reset` (which sets `idle s.fs (s.epoch + 1)`) and any commands `xs`, confirming `s.epoch` leaves `todo = []`, `.clean` is a no-op if `xs` has no `.confirm`, and every queued row was approved after `.reset`. | Overstates crash/restart fidelity: `.reset` models no journal, no durable intents, and no torn writes (zero replay is obtained for free by wiping RAM), and it assumes the restarted process remembers `s.epoch` to advance it to `s.epoch + 1`. |
| `round_trip` (`Policy.lean:77`) | If `applyChange live expected target ready` succeeds with `(r, after)`, then `ready` was true, `live = expected`, `after = target`, and `undo r current trusted confirmed` either restores `live` (when `current = target ∧ trusted ∧ confirmed`) or returns `.refuse`. | Yes, slightly: `docs/verification.md:56-57` says confirmed trusted undo against `target` returns the old image, whereas `round_trip` alone omits the negation on `.refuse` and would still hold if `undo` always refused (only `undo_exact` prevents that; see F4). |

**Vacuity and free-assumption check:**
- **Not vacuous:** `permitted_deletion` witnesses a real `.temp` deletion; `allow` has 11/1,280 true rows (including `.cache`, `.adminTemp`, `.adminFile`, `.managed`). In `Engine.lean`, `.managed` is intentionally unsatisfiable in `attempt` (double-guarded by `Clear` and `age` never returning `.unused`).
- **Assumed for free by the model:**
  - `FS := Nat → Option Obj` prevents path/slot aliasing, 8.3 short names, case twins, and multi-slot hard links by construction (`links = 1` is an unconstrained `Nat` field, not a property of `FS`).
  - `.emptyDir` is an unconstrained tag; `FS` does not enforce that an `.emptyDir` has no children pointing to it.
  - `Catalog` is immutable for the whole run (`.env` cannot redirect roots or introduce personal-folder overlap).
  - `step .clean` hardcodes `attempt c s.fs ctx r true`, so `delete_safe` never exercises `f.confirmed` inside `allow`.
  - Final validation and `erase` are atomic in one step; no journal or partial disposition exists.

---

## 2. Guard-weakening mutation results (scratch copies)

All 15 mutations ran on disposable copies of `formal/` outside the worktree against `lake build`, `lake env lean Audit.lean`, and `lake env lean --run Generate.lean` diffed against `formal/vectors_tests.blood`.

| ID | File & weakened guard | Result | Caught by / exploit witness |
| --- | --- | --- | --- |
| M01 | `Policy.lean`: drop `f.confirmed` in `allow` | Caught | `policy_sound` (`lake build`) |
| M02 | `Policy.lean`: drop `f.isolated` in `allow` | Caught | `policy_sound` (`lake build`) |
| M03 | `Policy.lean`: `undo` always returns `.refuse` | Caught (note) | `undo_exact` fails; **`round_trip` alone survives** (F4) |
| M04 | `Engine.lean`: `age` maps `newest > now` to `.recent` | **SURVIVED** | Witness deleted future-timestamped `.cache` file (F1) |
| M05 | `Engine.lean`: drop `r.scannedAt ≤ ctx.now` in `facts` | Caught | `attempt_safe` (`lake build`) |
| M06 | `Engine.lean`: drop `o.id = r.saved.id` in `facts` | Caught | `attempt_safe` (`lake build`) |
| M07 | `Engine.lean`: drop `o.info.links = 1` in `checked` | Caught | `attempt_safe` (`lake build`) |
| M08 | `Engine.lean`: drop `o.info.guarded = false` in `Clear` | **SURVIVED** | Witness deleted `guarded = true` file (F1) |
| M09 | `Engine.lean`: drop `o.info.busy = false` in `Clear` | **SURVIVED** | All 20 theorems & vectors passed (F1) |
| M10 | `Engine.lean`: drop `form = .file ∨ .emptyDir` in `Clear` | **SURVIVED** | Witness deleted `.reparse` leaf (F1) |
| M11 | `Engine.lean`: drop `c o.id = none` in `Clear` | **SURVIVED** | Witness deleted catalog root (F1) |
| M12 | `Engine.lean`: weaken `Folder` to `d.id = expected` | **SURVIVED** | Witness followed `.reparse` ancestor & deleted leaf (F1) |
| M13 | `Session.lean`: `confirm` ignores `n = s.epoch` | Caught | `invariant` (`lake build`) |
| M14 | `Session.lean`: `clean` leaves `todo := r :: rest` | Caught (tactic only) | Proof tactic broke; **all 20 theorem statements survive** with 1-line proof edit (F4) |
| M15 | `Session.lean`: `reset` sets `epoch := 0` | Caught | `epoch_mono` (`lake build`) |
| M17 | `Engine.lean`: drop `o.evidence = some true` in `Clear` | Caught | `failed_check` (`lake build`) |

---

## 3. Policy comparison with `docs/architecture.md` on `docs/safety` (`d7e247b`)

- **Exact match:** `Kind`, `Age`, `Facts`, `eligible`, and `allow` in `formal/Policy.lean` and `.claude/skills/safe-testing/examples/policy.blood` match `docs/architecture.md:12-32` (`d7e247b`) exactly (11 of 1,280 inputs allowed).
- **Mismatches (detailed in F2 & F4):**
  1. `docs/architecture.md:38,199` includes S17–S21 in `checked` and required evidence; `docs/testing.md` stops at S16 and `docs/verification.md` W01–W13 omits S17–S21.
  2. `docs/architecture.md:45-68` defines `Choice`/`Rules`, `can_clean`, `clean(t: Ticket) -> Vec<Outcome>`, and the elevated two-ticket boundary (`docs/architecture.md:89-100`); `Session.lean` models none of these and does not deduplicate `paths` (S09).
  3. `docs/architecture.md:184-192` and `docs/safety.md` require `t0003` (parent move blocked while sibling save succeeds), `t0010` (user-owned restrictive DACL fails `isolated`), and `t0011` (directory-only error 38 on `FileStreamInfo`); `docs/verification.md` W02/W05/W07/W08 omit them.
  4. `Policy.lean`'s `Record`/`undo`/`applyChange` has no counterpart in `docs/architecture.md` or Blood vectors, omits setting/user/scope/view, and lacks the `docs/safety.md:173` "already restored = no write" branch.
  5. `Engine.lean`'s `Meta` accepts `0` timestamps as valid, whereas `docs/safety.md:101` rejects missing timestamps.

---

## 4. Is the bridge to Blood real?

**Not yet for the product.** Today `core/core.blood` contains only `product()`, `python formal/check.py --core` fails (`unbound_name: allow`, `unbound_name: Kind`), and default `check.py` replays vectors only against `.claude/skills/safe-testing/examples/policy.blood` (12 lines of pure boolean logic). `undo`/`applyChange`, `Engine.age`, `Engine.chain`/`attempt`, and `Session` have no Blood bridge; `models_tests.blood`'s `Ticket` never calls `core` at all; and `check.py --core` disables `mutations(pkg)`.

**Before anyone may call the product verified, all of the following must be true:**
1. Production `core/` implements `Kind`, `Age`, `Facts`, `eligible`, `allow` (plus `age` cutoff and reversible-setting policy) under `caps: []`, and `python formal/check.py --core` passes **including** the mutation gate.
2. `just check-all` (and thus `scripts/integrate.py`) invokes `python formal/check.py --core` so proofs, vectors, and production `core` cannot drift on merge.
3. All surviving model holes in F1 and F4 are closed, and generated vectors or `verify.conform` differential tests bind `age`, `undo`/`applyChange`, and the real `platform`/`core` session state machine (replacing the uncoupled toy `Ticket`/`Race` structs).
4. Executable regressions exist and pass for **S01–S21** across MemFs, fault injection, fenced native NTFS (`W01–W13` + S17–S21), and disposable Windows client VMs (for elevation, weaker writers, real ACLs, and Windows-managed handler scope).
5. Claims remain scoped: Lean checks the model, vectors check `core` against the model, and native/VM tests check Windows premises — never Blood codegen, the NTFS driver, or user intent.

---

## 5. Safety check of `docs/testing.md` and `safe-testing`

- **Verdict on real-folder safety:** No described test deletes a real user or system folder on a developer or CI machine. `SKILL.md` mandates `MemFs` first and fenced `target/` fixtures for native work, forbids elevation and invoking real cleaners locally, and `docs/testing.md` restricts read-only probes of real system folders to disposable machines and real handler runs to throwaway network-less client VMs with no host mounts.
- **Tightening needed:** Close the three ambiguities in F5 (W08/W11 local vs throwaway VM split, fake-adapter-only `SUBST`/remote injection in W01, and explicit non-real-OS fencing for registry/pending/managed-handler tests and `"beyond it"` = sibling `keep/` inside the fixture TempDir).

---

## Commands run

- `python formal/check.py` — exit 0 (13 Lean jobs, 20 axiom reports, vectors matched, scratch Blood VM + native `passed=3 skipped=0`, 7/7 policy mutations caught).
- `just check-all` — exit 0 (`blood check`, `blood lint`, `blood test` `passed=3`, `python scripts/tests/test_integrate.py` 11/11 OK).
- `python formal/check.py --core` — exit 1 as expected (`unbound_name: allow`, `unbound_name: Kind` because `core` only exposes `product()`).
- Scratch mutation & witness scripts (outside the worktree) — reproduced all 16 guard-weakening mutations and 5 exploit witnesses listed in section 2.

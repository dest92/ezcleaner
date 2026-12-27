# Review 0044: Settings closing check

Verdict: PASS
Reviewed-Commit: 1d409068642c080749595ad33cc02c5f9025a50e

Completed the closing check of `feat/settings` at `1d409068642c080749595ad33cc02c5f9025a50e` on a scratch export (`_scratch/prover`, deleted after review). `SETTINGS_UNLOCKED` remained `false` throughout all runs and mutants; no registry write, delete, `SystemParametersInfo` set, or broadcast occurred. Review 0039 F1 and Notes 1–2 are closed, the shared-pages refactor (`pages.blood` / `records.blood`) preserves exactness across every record write, reservation, and `forget_setting` cut, the journal is unchanged in strictness relative to `8decac0`, and every gate passes.

## 1. Review 0039 F1, notes, probes, and targeted mutants

- **F1 (stale `Answer` before `ours_or_earlier`):** Closed in `d665a33` (`platform/settings.blood:218-230`) with regression coverage in `regressions/t0073_setting_conflict_tests.blood`. Repeated our review-0039 probe (`Answer { keep: true, seen: [.None, dword(0)] }` when live returned to `on(.Dark)`): now returns `.Conflict { now: on(.Dark) }` with `0` writes and `.On` preserved (exit 0).
- **Note 1 (`S02`, 12-byte NUL-terminated 5-digit `REG_SZ`):** Closed in `d665a33` (`regressions/t0070_setting_table_tests.blood:38`).
- **Note 2 (`seq` wraparound):** Closed in `1d40906` via `follow(seq)` in `platform/pages.blood` (`u64.MAX` wraps to `0` keeping odd/even slot parity) and `"t0074 numbers go round"`.
- **Notes 3–5 (`flush_keys` single-key, `user_sid` `Vec<u8>`, conservative `policy_set`):** Remain non-blocking notes.

Ran 9 targeted mutants (none on `SETTINGS_UNLOCKED`) via `heavy.sh` with `BLOOD_NO_VERDICT_CACHE=1`: **8 killed, 1 non-blocking test-gap survivor (`M9`)**.

| ID | Mutated guard | Result |
| --- | --- | --- |
| M1 | F1 fix: move `match answer` back inside `if !ours_or_earlier(r, now)` | Killed (50/51) |
| M2 | Note 1 fix: raise `digits` cap `> 10` to `> 12` | Killed (50/51) |
| M3 | Note 2 fix: `follow(u64.MAX)` wraps to `1` instead of `0` | Killed (50/51) |
| M4 | `pages.blood`: `placed` drops `n % 2 == at` parity check | Killed (48/51) |
| M5 | `pages.blood`: `unreserved` ignores non-matching bytes | Killed (17/51) |
| M6 | `pages.blood`: `seal_page` pads with `0` instead of content hash `fill` | Killed (48/51) |
| M7 | `records.blood`: `unseal` drops `user_len == 0` guard | Killed (50/51) |
| M8 | `records.blood`: `find` returns `.Nothing` instead of `.Damaged` for `Closed` next to damage | Killed (48/51) |
| M9 | `records.blood`: `empty_slots` writes zeros instead of `fresh(t)` | Survived (51/51) — note 1 |

## 2. Shared pages (`bfbbd83..1d40906`) and journal parity (`8decac0..1d40906`)

- **Shared `pages.blood` & `records.blood`:** `records.blood` now uses `pair`, `follow`, `unreserved`, and `seal_page` from `pages.blood` and initializes the 4,096-byte file with `fresh_file()` (two `unused(t, 0)`/`unused(t, 1)` sealed records per setting), starting real sequences at `2`. `seal_page` fills up to byte `504` with content-dependent `xxh64(content)` words (aligned to 8 bytes for all 0/1/2/3-spot records) plus the 8-byte checksum, preventing partial-write zero repair.
- **Cuts in record write, first reservation, and `forget_setting`:**
  - First reservation cut at any prefix `0..4096` satisfies `unreserved(data, fresh_file())` and is cleanly reserved again on next use (`t0074` tests every 256-byte prefix).
  - Cut mid-record write preserves the other slot (`follow` alternates slots `0`/`1`); if the surviving slot is `.Closed` (including `unused`), `two.hurt && r.state == .Closed` reports `.Damaged` rather than replaying or silently dropping state; if `.Open`/`.On`/`.Stuck`, `.Hurt(r)` reports `.Stuck` and allows exact `undo`.
  - Cut mid-`forget_setting` (`empty_slots` writing 1,024 bytes = `fresh(t)`): tested in `t0074` across all 128 8-byte prefixes when both slots were damaged, and verified by an extra live probe when only slot 0 was damaged next to a valid `seq = 5: Closed` in slot 1 cut at exactly `512` bytes (`state == .Damaged`, `writes == 0`, retry succeeds cleanly).
- **Journal parity vs `8decac0`:** `platform/journal.blood` only delegates `unreserved(data, whole)` to `pages.blood` with identical `virgin()` semantics; `platform/store.blood`, `platform/native/journal.c`, and `platform/gate_tests.blood` keep identical relative `NtCreateFile`, `FILE_OPEN_REPARSE_POINT`, `FILE_OPEN_NO_RECALL`, `share = 0`, `what < 0 || what > 2`, and `direct`/`ours`/`owned` checks. Zero weakening of the journal.
- **Docs (`docs/settings.md:24`):** Accurately reflects the shared-pages design and unused-record reservation; no false claims.

## 3. Gates run (via `heavy.sh`, `BLOOD_NO_VERDICT_CACHE=1`)

- `just check-all`: **PASS** (`blood check`, `blood lint`, `blood test` `259/259` passed, `python scripts/tests/test_integrate.py` `11/11` OK).
- `formal/gate` (`blood test --show-output`): **PASS** (`4/4` passed: 88 theorems + standard axioms + vectors current, 50/50 model mutants caught twice, 14/14 example policy mutants caught, and `core: production` 14/14 policy/age mutants caught).

## Notes (non-blocking)

1. **`M9` test gap (`regressions/t0074_setting_records_tests.blood`):** Existing `forget_setting` tests run with no other setting turned on, so writing zeros instead of `fresh(t)` in `empty_slots` still matched `unreserved(data, fresh_file())`. Adding a test that runs `forget_setting(t1)` while another setting `t2` is `.On` would kill `M9` (real `empty_slots` already writes `fresh(t)` and handles both cases).

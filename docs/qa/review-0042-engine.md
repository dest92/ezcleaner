Verdict: FAIL
Reviewed-Commit: 8decac0ae6482e071cc31efc6027b5cd3ef497c4

# Engine review A4: two pages, removal, and go(done) at 8decac0

Scope: export of `feat/engine` at `8decac0ae6482e071cc31efc6027b5cd3ef497c4`,
diff `5a656ab..8decac0ae6482e071cc31efc6027b5cd3ef497c4`. All changed production
files and changed eval diffs were read; no real deletion, elevation, registry or
real folders were touched. Work and probes were inside
`F:/Trabajo/ezcleaner/.worktrees/_scratch/reviewer/`. The scratch copy and its
temporary probe files and logs were removed after the checks.

## Findings

### F1 [Major: journal hides damage, false safety claim] `platform/journal.blood:97-113`

`unreserved(data)` accepts any byte slice up to 8 KiB for which every byte is
either zero or equal to the corresponding byte of `virgin()`. `journal()` then
writes `virgin()` over the file and returns a clean journal (`unknown=0,
gap=false`). That is not only the first-reservation state: a reserved (or
partially used) file that is damaged/truncated can still be a bytewise subset of
`virgin()`, and is silently rewritten instead of reporting damage.

Evidence, run with `sh _briefs/heavy.sh blood test -k zzadv --no-color` on the
clean target using temporary `regressions/zzadv_tests.blood` (exit 1, 1 passed,
2 failed; probe file removed afterwards):

1. Call `journal()` on a fresh `Store.Memory` disk, so the 8192-byte two-page
   virgin journal is filled and flushed. Snapshot it; zero the single byte at
   offset 4096 (the first byte of the newest page, nonzero in the valid page).
   `regressions.journal.told(Disk { safe: ... })` returns
   `Some(Told { unknown: 0, gap: false })`: a damaged newest page is reported as
   clean instead of as a gap. Probe assertion that damage must be refused or
   reported as a gap failed at `zzadv_tests.blood:12`.
2. Reserve a journal, `begin()`, `intend()` three marks (so `told` correctly
   reports `unknown=3, gap=false`), then supply an all-zero 8192-byte file.
   `told` returns `Some(Told { unknown: 0, gap: false })`: the three unreported
   rows and the fact of damage both vanish, and `journal()` rewrites the file as
   clean. Probe assertion failed at `zzadv_tests.blood:29`.

This contradicts `docs/safety.md:85` ("Every byte belongs to a page, so no
damage goes unnoticed"; "Unknown rows and gaps are reported until the user's
next confirmed clean") and the direction that `unreserved()` must not accept
damage that looks like a fresh reservation. Existing tests codify the unsafe
behaviour: `platform/journal_tests.blood:83-90` asserts that every prefix of
`virgin()` (`whole[0..n]`, `n=1/4096/8191`) is unreserved, and
`regressions/t0075_two_pages_tests.blood:138-152` and
`regressions/t0055_reset_tests.blood:84-91` expect an unfinished reservation to
be rewritten silently, including zero-filled files.

Smallest safe fix: do not guess from arbitrary content that a file is an
unfinished reservation. Treat a known freshly created zero-length file as
unreserved; otherwise use `judge` and return `Lost` for a short/damaged file so
the existing reset flow reports the previous result unknown (and update
`t0075`/`t0055`/`journal_tests` accordingly). If a silent first-reservation
retry must remain, it cannot use bytewise subsets of `virgin()`: at minimum
require sector-aligned complete zero or complete `virgin()` sectors, and still
fail closed for a full all-zero file; do not silently clear `unknown=3` or a
damaged page.

### F2 [Minor: false test claims about outcome codes] `platform/journal_tests.blood:76-80`, `regressions/t0053_journal_codes_tests.blood:4,13-15`

`Outcome` has five variants (`Removed`, `Requested`, `Skipped`, `Unknown`,
`Unattempted`), but `result_code` intentionally maps `Removed` and `Requested`
to the same code 1 (`platform/journal.blood:57-59`). The test at
`platform/journal_tests.blood:76` is named "journal: every outcome has its own
code" while line 78 asserts the opposite (`result_code(.Removed) ==
result_code(.Requested)`). `regressions/t0053_journal_codes_tests.blood:4`
repeats "every outcome has its own code" and its settle call does not even
include `.Removed`; line 8 also calls sequence numbers 0,1,2,4 "Pages". Rename
the tests to the actual contract (e.g. "each result class has a code") and fix
the comment, or include and explicitly document the shared code; do not leave a
false test name.

## Verified

- `just check-all` at `8decac0ac`: exit 0; `blood check` ok, `blood lint` 0
  findings; `blood test` `picked=221 executed=221 passed=221 failed=0 skipped=0
  refused=0`; Python `scripts/tests/test_integrate.py` 11 tests OK.
- Pages/pair cuts and reset: existing `t0075` every-sector-cut suite passed.
  Own probe iterated all 256 first-page sector subsets of `reset_journal()`
  from three damaged states (both pages invalid, two valid non-neighbors, and a
  wrap state with page 1 = `u64.MAX`); every result was `None`/`Lost` or
  `Some(gap=true)`, never a clean journal (1 probe passed).
- Damage in one/both pages at arbitrary offsets, wrap numbers, truncation and
  reset cuts are covered by `t0042`, `t0044`, `t0055`, `t0061`, `t0064`,
  `t0065`, `t0075`; all passed at the clean target.
- `go(done)`: `t0076` passed, checking the exact `finished` sequence at every
  batch start and row (including the duplicate count at batch starts); `t0047`
  passed cancellation before the second row and mid-run changes. Note:
  `run_batch` rejects a batch from `unit_barred` at `platform/run.blood:156-159`
  and fills its rows as skipped without a per-row `go` callback; the wording
  "before each batch and each row" in `docs/architecture.md:78` is broader than
  that skipped-batch path (normal batches and rows match).
- Path storage: `Plan.row` (`platform/plan.blood:41-50`) builds every preview,
  rescan and pending path from the same names/places; `pin`, `verify`,
  `same_group` and `run_batch` all use that path/place chain. Item no longer
  stores a duplicate row path; no inconsistency found.
- Removal logic: `t0077` passed (held-attrs file/folder stay `Requested`, a new
  object with the same name is not touched, old row becomes `Removed`);
  `hold_tests` new-object assertion passed; `gone` does one read-attribute open
  below held parents, compares ID and closes. `docs/safety.md:76,79` and
  `docs/architecture.md:77` match the code and tested outcomes.
- All 21 `Regression-Change`-listed eval changes were inspected; they adapt
  the old ring/codes to two pages, move the long-run/cut coverage to `t0075`,
  and make removal assertions stronger (`.Removed` where disk is checked),
  with no weakened safety assertion found. New `t0075`/`t0076`/`t0077` add
  cut, count and removal coverage.

## Own mutants (changed lines)

Run from the scratch export with the heavy wrapper and temporary mutation
helpers (M1-M4 via `mutants_run.py`, M5-M10 via `mutants_direct.py`); every
mutant was killed by a committed test (all commands exit 1 unless noted):

| Mutant | Change | Killed by |
| --- | --- | --- |
| M1 `follow` wrap | removed `seq == MAX -> 0` | `t0064` (2 tests) |
| M2 `pair` wrap order | disabled `follow(b) == a` branch | `t0061` (2 tests) |
| M3 `placed` parity | accepted even sequence in page 1 | `journal_tests` neighbor test |
| M4 `judge` unknown | forced `unknown = 0` | `t0042` torn record |
| M5 `judge` reset gap | dropped `p.step == .Reset` | `t0055` (also own reset-sector probe) |
| M6 `unreserved` byte check | accepted any byte subset | `t0042` foreign content |
| M7 reset sequence | always chose sequence 0 | `t0055` short/foreign file |
| M8 `begin` clear gap | kept old `gap` | `t0042` torn record |
| M9 `write` phase | did not mark `Dead` on a failed write | `t0042` nothing accepted |
| M10 `go` count | passed `r.out.len() + 1` | `t0076` count test |

M5 passed if only `t0044 the reset says...` was selected (because that fixture
also leaves the other page invalid); `t0055` and the own wrap/non-neighbor
sector probe catch it.

## Other notes

- Own temporary tests/probes were removed; no product file in the reviewed
  branch was changed by this review.
- `docs/safety.md:83,87` and journal checks outside `unreserved()` otherwise
  match the implementation; all changed eval files compile and pass in the
  clean target.

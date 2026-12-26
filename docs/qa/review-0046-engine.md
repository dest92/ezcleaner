Verdict: PASS
Reviewed-Commit: 8720daff78887c169b1ae983f292b6aa5ed573b3

# Engine closing check: review 0042 F1 at 8720daf

Scope: `git diff 19affd8 8720daff78887c169b1ae983f292b6aa5ed573b3`
(11 files). Export was in
`F:/Trabajo/ezcleaner/.worktrees/_scratch/reviewer/repo`; work stayed in the
export. No customer folders, real deletion, windows or elevation were touched.
The scratch directory and its temporary probes were removed at the end.

## F1: damage is now told, not hidden

At `platform/journal.blood:97-118`, only an empty file initializes silently at
first use. A nonempty short or unsound file is first judged; if `unreserved()`
does not accept it, `journal()` returns `Lost`. If it is a zero/subset-of-first-
pages shape, `start_over()` writes a newest `Reset` page (and completes a short
file) before `judge()`, so a gap is returned. `reset_journal()` still refuses
unreserved sounds and files over 8192 bytes, and writes only through
`start_over()` on damaged files.

Evidence ran in the export with temporary `regressions/zz_close_tests.blood`
(all four passed after the final probe correction, exit 0; file removed):

- Both review-0042 probes: a zeroed or altered byte at sampled offsets
  (`0, 8, 16, 24, 32, 40, 104, 128, 1000, 4095, 4096, 4104, 5000, 8191`) on a
  reserved journal was refused or a gap, never clean; the three-intent image
  still reported `unknown=3` before zeroing, and all-zero files of 8192, 8191,
  5000, 4096 and 1 byte were always a gap, never clean.
- All-zero after a real completed run (`run(2, 64)`): sizes 8192, 8191, 5000,
  4096 and 1 returned `gap=true` twice in a row. A full all-zero file stayed a
  gap on two starts, then one completed run cleared it (`gap=false`).
- Short files: sizes 1, 2, 7, 8, 40, 512, 1000, 4095, 4096, 4097, 5000 and 8191
  with all-zero, `0xFF`, a nonzero pattern, fresh-image prefix and open-image
  prefix were all refused (`Lost`) or a gap, never clean. Nonempty short files
  reached a gap either automatically or through `reset_journal`; size 0 started
  silently with `unknown=0, gap=false`.
- Cuts while setting up: every 256 sector subset of the first reset page on an
  all-zero full start and on a valid-page/zero-page start gave only `Lost` or a
  gap. A cut page-1 extension also stayed damaged or gapped. Repeating a cut
  after a first cut remained refused/gapped; no clean result appeared.
- Existing `t0044`, `t0055`, `t0075`, `t0078` and related journal tests all
  passed in the gates run below.

## F2, names, and `damaged()` behavior

- Renamed names match their assertions: `platform/journal_tests.blood:76`
  states Removed/Requested share a result and others have distinct codes;
  `platform/journal_tests.blood:83` states the unreserved shape limits;
  `regressions/t0053_journal_codes_tests.blood:5` now includes all five
  outcomes and the comment says numbers 0/1 are reservation; its codes array
  is `[1,2,3,4,1]` (Requested=Removed=1), matching `result_code`.
  `t0055:84` matches its zero-size and 5000-byte cases.
- `platform/cleaner.blood:100-105,152-166`: `damaged()` still does
  `claim`, `yield_desk`, `clear`, then the same `Engine.past` mapping
  (`Stop.Journal -> damaged`, all other failures propagate), same `draw` and
  same cancelled-desk check that only stores `reset` when not cancelled.
  Existing `t0044`, `t0056`, `t0063`, `t0066` passed. In the changed-line
  mutants below, both the cancel return and store checks were killed.

## Changed documentation sentences

`docs/safety.md:85` now says only empty/missing is first-use silent, short/no
sound page is damaged, zero/first-page shapes are set up again without asking
and told as a gap, any other damaged file is refused until reset, and gaps
persist until the next confirmed clean. That matches `journal.blood` and
`reset_journal`; the longer-than-8192 and unreadable exceptions remain the
previously approved behavior (`t0044` keeps a longer file untouched and
`docs/safety.md:87` says unreadable is not reset). In context of the 8 KiB
journal this is accurate.

Notes:
- `t0078:51`'s title says every prefix, while its loop samples prefixes
  (`n % 512`/`n % 97` filtering). The underlying property holds by
  `unreserved()`: every nonempty proper prefix of `virgin()` is accepted and
  `judge()` rejects the length, so `journal()` writes the Reset gap; sampled
  prefixes and all lengths in the probe passed.
- `t0075` retains the pre-existing sampled sector-set loop for page-size
  combinations; no assertion was weakened.

## Gates and mutants

`sh F:/Trabajo/ezcleaner/.worktrees/_briefs/heavy.sh just check-all` at the
clean `8720daf` export: exit 0, 350/350 Blood tests passed (4/4 formal tests),
`blood check` and `blood lint` clean.

Eight mutants were run from the changed lines with targeted tests; all were
killed (exit 1):

| Mutant | Changed line | Killed by |
| --- | --- | --- |
| C1 drop `same_bytes` from `unreserved` | `platform/journal.blood:100` | `journal_tests` "what a cut" |
| C2 skip byte-list check in `unreserved` | `platform/journal.blood:101` | `t0044 the reset says` |
| C3 disable damaged refusal in `journal` | `platform/journal.blood:115` | `t0044 the reset says` |
| C4 treat one-byte file as first use | `platform/journal.blood:109` | `t0078 every prefix` |
| C5 drop length limit in reset | `platform/journal.blood:141` | `t0044 a sound` |
| C6 disable cancellation return in `question` | `platform/cleaner.blood:164` | `t0076` (3 picked, 1 failed) |
| C7 store reset even when cancelled | `platform/cleaner.blood:161` | `t0076` (3 picked, 1 failed) |
| C8 ignore `whole` result in `question` | `platform/cleaner.blood:158` | `t0044 the reset has` |

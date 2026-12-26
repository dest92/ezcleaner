# Review 0012: closing review 0009

Verdict: PASS
Reviewed-Commit: ae33e3089726fe1519d5357ef4c6e36dcb7847b7

2026-12-26. T1-T10 and the lines changed since `e106e33584652aa657f5a49997b89c93df5d0e96` in
`docs/research/tweaks.md`. v1 is exactly A1, A2, A3 and A10, as the text says.

| ID | State | Where the text answers it |
|----|-------|---------------------------|
| T1 | Closed | Section 3: flushed record bound to the SID, conditional undo, partial rollback |
| T2 | Closed | A10 uses `SPI_GETMOUSE` / `SPI_SETMOUSE`; array order and off values are right |
| T3 | Closed | A1 and A2 use `SHGetSetSettings`; registry read only to restore absence |
| T4 | Closed | A6 and A9 dropped |
| T5 | Closed | A7 and A8 are candidates, DWORDs marked inferred |
| T6 | Closed | Explorer is never restarted |
| T7 | Closed | A4 dropped |
| T8 | Closed | A3 notification marked unverified; skipped under a contrast theme |
| T9 | Closed | Policy, SID and hive guards; no atomic write assumed |
| T10 | Closed | Edition limit and default conflict recorded; A12 not v1 |

## Notes for the tweak spec (not blocking)

- Section 3 covers a failed write while running, not a crash between the two A3 writes. Undo
  would then refuse, which is safe but leaves a mixed state. As `docs/safety.md` "Recovery"
  requires, compare both the prior and applied images after a crash. Treat "already prior" as
  restored, with no write.
- `NoFolderOptions` hides the Folder Options dialog; it is a conservative guard, not proof that
  no other policy controls A1 or A2 `[I]`.

## Commands and environment

- `git diff --stat e106e33 HEAD`: the research and review 0009 only.
- Read-only. No registry read or write. `just check-all` not run: Markdown only.
- Windows 11 Pro 10.0.26100. Source pages were not fetched again, except as checked in review
  0009; the new citations [17]-[19], [21]-[23] were not all opened.

VM checks listed in the document are still pending.

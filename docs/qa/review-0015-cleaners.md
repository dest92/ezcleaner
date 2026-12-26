# Review 0015: closing review 0011 and the v1 alignment

Verdict: PASS
Reviewed-Commit: 9e6dd24f71e19ccd84789907705a558dffd4388c

2026-12-26. Lines changed since `cdcc50d0edc043c31ff3c7e127da17f0a1e880d4` only. Line numbers
(L) refer to `docs/research/cleaners.md`. Contract means `docs/safety.md` at
`4fecbec1fe9f7d1c5d89f5e234b14dcfe27167a1`.

| ID | State | Where the text answers it |
|----|-------|---------------------------|
| C1 | Closed | L46: "skip busy files", no Explorer condition |
| C2 | Closed | L42: group rule, recent or skipped descendant, pending restart |
| C3 | Closed | L7-10: pinned to the contract commit |
| C4 | Closed | L45: no games condition; L49-56: advanced items need the protected helper |

- **v1 rows (L42-47):** the same seven scopes, ages and owners as "What may be deleted", and
  nothing more.
- **Advanced (L63-72):** all eight items are `candidate`.

## Notes (not blocking: nothing here ships or changes what v1 deletes)

- L87-88 and L134 say `DownloadsFolder` is banned in `safety.md`, and L105 says the same of the
  `Temporary Files` handler. At the pinned commit both bans are in `docs/advanced.md`.
- L104-105 list the WER and `Temporary Files` handlers as candidates. `docs/advanced.md` says
  never to offer them; it is not approved, but the research should not suggest otherwise.

## Commands and environment

- `git diff --stat cdcc50d 9e6dd24`: research and review 0011 only.
- `git show 4fecbec:docs/safety.md`, compared row by row; `docs/advanced.md` searched.
- Read-only. No handler, cleanup tool or registry access. `just check-all` not run: Markdown only.
- Windows 11 Pro 10.0.26100.

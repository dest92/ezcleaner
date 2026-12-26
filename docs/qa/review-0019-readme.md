# Review 0019: README

Verdict: FAIL
Reviewed-Commit: 1adeedb05a33a21964d2d9434f3172f7b942778b

2026-12-26. Line references are to `README.md` by section. Checked against `main` (709acc2),
`docs/safety` (4fecbec), `docs/verification` (e231703), `feat/scan` (f6342de), `feat/ui`
(f1573dd).

## Findings (blocking)

| ID | Severity | Where | Problem | Smallest fix |
|----|----------|-------|---------|--------------|
| R1 | High | Screenshot | The image shows "npm, pip, cargo" and "discord, slack, code" as things to delete, mostly preselected. v1 covers only NuGet and Discord. "Sample data" says the numbers are invented, not that the categories are wrong. | Caption it as a design mock-up whose categories are not all in v1, or retake it from a UI that matches the table. |
| R2 | High | Lean table, "Tested" | "The same rules in an example written in Blood" overclaims. `docs/verification.md` compares only `eligible`, `allow` and `age` with the model, not preview, ticket, Temp groups or undo. | "The age rule and the yes/no decision, in a Blood example." |
| R3 | Medium | "Settings go back..." and Lean table, "Proven" | Undo is not unconditional. The contract and the model restore only while the value is still the one ezcleaner wrote, and otherwise refuse. | Add "unless something else changed them since". |
| R4 | Medium | Build and test | `just check-all` needs PowerShell 7: `justfile` sets `windows-shell` to `pwsh.exe`. It is not listed, so a stock Windows PC cannot run it. | Add PowerShell 7 to the requirements. |

## Before publishing (not a README edit)

`origin/docs/verification` is at 65a1935 and `origin/feat/ui` at 22d3ba3, behind the commits
named above. On GitHub the Lean branch is still the version whose review 0007 failed. Push both,
or the statements about the model are not what a reader finds.

## Notes (not blocking)

- "Temporary files in one group at a time" does not say the rule: a top-level Temp folder is
  skipped whole if anything in it is recent or in use.
- Jargon before the middle: "without elevation", "cleanup handlers", "disposable VM", "NuGet",
  branch names. "Without administrator rights" is enough for "elevation".
- Repetition: the branches are listed in Status and again at the end.
- "Later" items "need elevation or Windows cleanup handlers": the draft leaves open that the
  Recycle Bin may need neither (`docs/advanced.md`, I7).

## Checked and true

- v1 table scopes and ages, the four settings, and the out-of-scope list match the contract.
- No deletion or settings-write call was found in `app`, `platform` or `core` on `feat/scan` or
  `feat/ui`; the `feat/ui` data is marked invented.
- Relative links and the image path exist in this commit; the four external links checked
  return 200; the repository is public.

## Commands

- `blood build app --dev -o target/ezcleaner.exe`: exit 0.
- `just check-all`: exit 0 (check, 0 lint findings, 3 Blood tests, 11 Python tests).
- Lean checks were not run. Windows 11 Pro 10.0.26100, Blood 0.0.23.

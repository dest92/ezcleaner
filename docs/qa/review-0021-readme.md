# Review 0021: README recheck

Verdict: PASS
Reviewed-Commit: d1dee84ecb5ea46e223f6d79c466059442ec1d19

2026-12-26. Rechecked `README.md` and `docs/assets/window.png` against `docs/safety` (`1ff23b8`), `docs/verification` (`e231703`), `feat/scan` (`f6342de`), `feat/ui` (`1ebade5`) and `main` (`709acc2`). All four findings from `docs/qa/review-0019-readme.md` are closed, every line changed since `1adeedb05a33a21964d2d9434f3172f7b942778b` is true, and all links and the image resolve.

## Review 0019 findings

| ID | Status | Evidence in `d1dee84` |
| --- | --- | --- |
| R1 | Closed | `docs/assets/window.png` was retaken from `feat/ui` (`1ebade5`, `app/sample.blood`). It shows the exact six v1 categories (`navegadores`, `temporales`, `caché de gráficos`, `nuget` unchecked, `discord`, `miniaturas`) and no out-of-scope categories (`npm`, `pip`, `cargo`, `slack`, `code` are gone). Labeled `*Sample data.*`. |
| R2 | Closed | Lean table "Tested" now reads *"The age rule and the final yes or no, in an example written in Blood, not yet in the app."*, matching `docs/verification:docs/verification.md` (`eligible`, `allow` and `age` against the example; production `core` pending). |
| R3 | Closed | "How it stays safe" adds *"unless something else changed them since"*, and Lean table "Proven" adds *"or refuses"*, matching `docs/safety:docs/safety.md` and `docs/verification:formal/Policy.lean` (`undo_exact`). |
| R4 | Closed | "Build and test" lists PowerShell 7, matching `justfile` (`windows-shell := ["pwsh.exe", ...]`). |

## Other changed lines since `1adeedb`

- Line 13 (*"without administrator rights"*): matches `docs/safety` and `feat/scan`.
- Line 17 (*"Temporary files; a folder is skipped whole if anything in it is recent or in use"*): matches the Temp group rule in `docs/safety` and `feat/scan:platform/scan.blood`.
- Line 26 (*"Most need administrator rights or Windows' own cleanup tools, so they wait until they are tested on a virtual machine; drafts are on `docs/safety`."*): matches `docs/safety:docs/advanced.md` (including `I7` Recycle Bin).

## Links, image and checks

- Image (`docs/assets/window.png`) and all relative links (`regressions/`, `AGENTS.md`, `docs/rdd.md`, `scripts/integrate.py`, `docs/team.md`, `LICENSE`, `docs/research/tweaks.md`) exist in `d1dee84`.
- All four external links (`blood-lang.org`, `github.com/dest92/ezcleaner/blob/docs/safety/docs/safety.md`, `lean-lang.org`, `github.com/ChrisTitusTech/winutil`) returned HTTP 200.
- `just check-all` on `docs/readme`: exit 0 (`blood check`, `blood lint`, `blood test` 3/3 passed, `test_integrate.py` 11/11 OK).

## Note (not blocking)

- In `feat/ui` (`app/sample.blood`), `discord` (`170 MB`) starts checked and is included in the `3,4 GB` sample total while `OPEN_APP_NOTE` below the list says Discord is open and skipped until closed. That is a sample-data quirk on `feat/ui`, not a README inaccuracy, since the screenshot is labeled `*Sample data.*`.

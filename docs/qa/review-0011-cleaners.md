# Review 0011: closing review 0005

Verdict: FAIL
Reviewed-Commit: cdcc50d0edc043c31ff3c7e127da17f0a1e880d4

2026-12-26. Lines changed since `b33adf564e4d98b50b11eaaa6b55d48b0fb948b7` only. Line numbers
(L) refer to `docs/research/cleaners.md`. Safety means `docs/safety.md` at
`d7e247b4642dc57fa074f5fa5f9a12273bde54bb`.

R1-R9 are closed. R10 is open: the v1 list now matches in items, paths, name grammars, ages,
mechanisms and warnings, but some row conditions do not. The fixes are a few lines.

## Review 0005 findings

| ID | State | Where the text answers it |
|----|-------|---------------------------|
| R1 | Closed | L50-54: unelevated app, one elevated run per item |
| R2 | Closed | L100: WER deferred, whole scope and `-purgestores` stated |
| R3 | Closed | L56-58, L62-68, L80-85: keys, `IEmptyVolumeCache`, scope marked `[U]` |
| R4 | Closed | L52-54, L82-85, L130-131: `cleanmgr`, `StateFlags*` and `DownloadsFolder` banned |
| R5 | Closed | L65: engine and strict grammar, no PowerShell |
| R6 | Closed | L67-68: both dump handler scopes |
| R7 | Closed | L63: required warning, scope `[U]` |
| R8 | Closed | L101: full list, candidate only |
| R9 | Closed | Unsupported claims removed or marked `[U]` / `[I]` |
| R10 | Open | See C1-C3 |

## Open findings

| ID | Severity | Line | Finding and required change |
|----|----------|------|------------------------------|
| C1 | Medium | 45 | M5 adds "Explorer not running". Safety has no such condition; its owner check covers Chrome, Edge, Discord and NuGet. Explorer is normally always running, so as written thumbnails are never cleaned. Remove it and keep "skip busy files". |
| C2 | Medium | 41 | M1 says only "skip busy/blocked subtrees". Safety S18 also disqualifies the whole first-level Temp folder for one **recent** descendant, and S19 skips pending-restart targets. A reader applying the 7-day age per file would delete old files beside recent ones. State the group rule or point to "Activity and time" explicitly. |
| C3 | Low | 7-9 | The "single source" is pinned to `49924d5`, which is superseded. Pin `d7e247b`. |
| C4 | Low | 44, 50-54 | M4 adds "games/3D apps not running", which safety does not require or define. L50-54 omits that Advanced needs the protected, separately installed helper (safety S15; architecture "Advanced boundary"). Match both. |

## Commands and environment

- `git diff --stat b33adf5 cdcc50d`: research and review 0005 only.
- `git show d7e247b:docs/safety.md` and `docs/architecture.md`: compared with every v1 row.
- Read-only. No handler, cleanup tool or registry write. `just check-all` not run: Markdown only.
- Windows 11 Pro 10.0.26100.

Handler scopes remain unverified until VM runs, as the document says.

# ezcleaner

A minimal Windows cleaner and optimizer, written in [Blood](https://blood-lang.org/) with its native UI.

**Status: early development.** There is no release. The window is on `feat/ui` and shows sample data; a read-only scan is on `feat/scan`. Nothing can delete anything yet.

<img src="docs/assets/window.png" alt="ezcleaner window with sample data" width="360">

*Sample data.*

## What it will do

The first version cleans regenerable files of the signed-in user, without elevation:

| Category | What it is | Minimum age |
| --- | --- | --- |
| Temp | Temporary files in one group at a time | 7 days |
| Browser | Chrome and Edge caches | none |
| Discord | Discord graphics cache | none |
| Shader | Direct3D shader cache | none |
| Thumbnails | Explorer thumbnail cache files | none |
| NuGet | NuGet package cache, off by default | none |

Deletion is permanent, and caches may be downloaded or rebuilt; the graphics cache can slow the next launch. The first version also offers four reversible settings: show file extensions, show hidden items, dark theme, and disable mouse acceleration. Startup entries stay read-only for now.

Later: Windows.old, update leftovers, Delivery Optimization, memory dumps, the Recycle Bin, Prefetch and Windows Temp. They need elevation or Windows cleanup handlers, so they wait for a disposable VM and its warnings; drafts are on `docs/safety`. Out of scope: Windows Error Reporting, registry cleaning, restore points and event logs.

## How it stays safe

These are the rules the engine must meet before it may delete anything. The engine is not written yet.

- Only listed folders are touched; anything else, and any doubt, is skipped.
- You see the list and confirm before anything is removed.
- Anything that changed or is in use is skipped.
- Nothing needs administrator rights.
- Settings go back to exactly what you had.

The [full contract on `docs/safety`](https://github.com/dest92/ezcleaner/blob/docs/safety/docs/safety.md) has the details.

## What Lean proves

Lean checks the model, not the Blood code or Windows. After review 0007, the corrected model at `e231703` on `docs/verification` is being reviewed again. Its verification notes say the gate now catches every one of its 41 weakened rules twice and each of 14 policy weakenings fails the vectors; the product stays unchecked until production `core` has `allow`.

| Proven | Tested | Assumed |
| --- | --- | --- |
| In the model, deletions match a confirmed, unchanged row and undo restores exact values. | Vectors match the model on an example policy, not production `core`. | Windows reports the truth and `platform` passes it on correctly. |

## Build and test

Requires Windows x64, Blood 0.0.23, Clang 16+ with `lld-link`, the Windows SDK, Python 3 and `just` on PATH.

```powershell
blood build app --dev -o target/ezcleaner.exe
just check-all
```

`blood build` makes the starter window. `just check-all` runs `blood check`, `blood lint`, `blood test` and the integration harness. The Lean checks are not wired into `just check-all` yet.

## How the repository works

- Work happens on a branch in its own worktree, with one owner per file.
- Every bug and review finding becomes a deterministic eval in [regressions/](regressions/). Rules: [AGENTS.md](AGENTS.md) and [docs/rdd.md](docs/rdd.md).
- Another agent reviews an exact commit (`Verdict: PASS` and `Reviewed-Commit:` in `docs/qa/`); any later code change needs a new review.
- [scripts/integrate.py](scripts/integrate.py) checks the tip, the review, untouched evals and `just check-all` before merging. Roles: [docs/team.md](docs/team.md).

## Layout, license and credits

```
core/        pure rules, caps: []
platform/    Windows and file system access
app/         window, drawing and state
regressions/ deterministic evals
docs/        rules, research, specs and reviews
scripts/     integration checks
```

On other branches: `feat/scan` (read-only scan), `feat/ui` (six screens, textures, fonts), `docs/safety` (contract and ADR), `docs/verification` (Lean model).

License: [MIT](LICENSE). Built with [Blood](https://blood-lang.org/) and its `pkg/ui`. Tweak research comes from [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil) (MIT), with sources in [docs/research/tweaks.md](docs/research/tweaks.md). The window on `feat/ui` uses the Anton and OpenMono fonts under the SIL Open Font License.

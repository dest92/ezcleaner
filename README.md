<div align="center">

<img src="docs/assets/banner.png" alt="ezcleaner. Cleans the junk. Asks first." width="100%">

**A minimal cleaner and optimizer for Windows, written natively in Blood.**

[![Status](https://img.shields.io/badge/status-early%20development-E8304A?style=flat-square&labelColor=090909)](docs/progress.md) [![Platform](https://img.shields.io/badge/platform-Windows%20x64-E3E1DD?style=flat-square&labelColor=090909)](#build-and-test) [![Blood](https://img.shields.io/badge/blood-0.0.23-E8304A?style=flat-square&labelColor=090909)](https://blood-lang.org/) [![Lean](https://img.shields.io/badge/rules%20modelled%20in-Lean%204-E3E1DD?style=flat-square&labelColor=090909)](#what-lean-proves) [![License: MIT](https://img.shields.io/badge/license-MIT-E8304A?style=flat-square&labelColor=090909)](LICENSE)

[What it does](#what-it-will-do) • [Safety](#how-it-stays-safe) • [Lean](#what-lean-proves) • [Build](#build-and-test) • [How we work](#how-the-repository-works) • [License](#layout-license-and-credits)

<img src="docs/assets/window.png" alt="ezcleaner window with sample data" width="400">

*The real window, with sample data.*

</div>

> **Nothing can delete anything yet.** There is no release. The window is on `feat/ui` and a read-only scan is on `feat/scan`.

<img src="docs/assets/rule.png" alt="" width="100%">

## What it will do

The first version cleans regenerable files of the signed-in user, without administrator rights:

| Category | What it is | Minimum age |
| --- | --- | --- |
| Temp | Temporary files; a folder is skipped whole if anything in it is recent or in use | 7 days |
| Browser | Chrome and Edge caches | none |
| Discord | Discord graphics cache | none |
| Shader | Direct3D shader cache | none |
| Thumbnails | Explorer thumbnail cache files | none |
| NuGet | NuGet package cache, off by default | none |

Deletion is permanent, and caches may be downloaded or rebuilt; the graphics cache can slow the next launch. The first version also offers four reversible settings: show file extensions, show hidden items, dark theme, and disable mouse acceleration. Startup entries stay read-only for now.

Later: Windows.old, update leftovers, Delivery Optimization, memory dumps, the Recycle Bin, Prefetch and Windows Temp. Most need administrator rights or Windows' own cleanup tools, so they wait until they are tested on a virtual machine; drafts are on `docs/safety`. Out of scope: Windows Error Reporting, registry cleaning, restore points and event logs.

## How it stays safe

These are the rules the engine must meet before it may delete anything. The engine is not written yet.

- Only listed folders are touched; anything else, and any doubt, is skipped.
- You see the list and confirm before anything is removed.
- Anything that changed or is in use is skipped.
- Nothing needs administrator rights.
- Settings go back to exactly what you had, unless something else changed them since.

The [full contract on `docs/safety`](https://github.com/dest92/ezcleaner/blob/docs/safety/docs/safety.md) has the details.

## What Lean proves

[Lean](https://lean-lang.org/) is a proof checker. We use it on a small model of the deletion rules: whatever is on the disk, and whatever changes while cleaning, the model only removes an item you saw, confirmed and that has not changed since.

It checks the model, not the Blood code or Windows. Tests have to cover that gap, and most are still to be written. The model lives on `docs/verification` and is under review.

| | What it covers today |
| --- | --- |
| Proven | In the model, only confirmed and unchanged items are removed, and undo restores the exact old value or refuses. |
| Tested | The age rule and the final yes or no, in an example written in Blood, not yet in the app. |
| Assumed | Windows reports files truthfully, and the app passes that on correctly. |

<img src="docs/assets/rule.png" alt="" width="100%">

## Build and test

Requires Windows x64, Blood 0.0.23, Clang 16+ with `lld-link`, the Windows SDK, PowerShell 7, Python 3 and `just` on PATH.

```powershell
blood build app --dev -o target/ezcleaner.exe
just check-all
```

`blood build` makes the starter window. `just check-all` runs `blood check`, `blood lint`, `blood test` and the integration harness. The Lean checks are not wired into `just check-all` yet.

## How the repository works

- Work happens on a branch in its own worktree, with one owner per file.
- Every bug and review finding becomes a deterministic eval in [regressions/](regressions/). Rules: [AGENTS.md](AGENTS.md) and [docs/rdd.md](docs/rdd.md).
- Another agent reviews an exact commit (`Verdict: PASS` and `Reviewed-Commit:` in `docs/qa/`); any later code change needs a new review.
- [tools/integrate.blood](tools/integrate.blood) checks the tip, the review, untouched evals and `just check-all` before merging. Roles: [docs/team.md](docs/team.md).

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

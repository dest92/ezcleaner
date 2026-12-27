<div align="center">

<img src="docs/assets/banner.png" alt="ezcleaner. Cleans the junk. Asks first." width="100%">

**A minimal cleaner and optimizer for Windows, written natively in Blood.**

[![Status](https://img.shields.io/badge/status-early%20development-E8304A?style=flat-square&labelColor=090909)](docs/progress.md) [![Platform](https://img.shields.io/badge/platform-Windows%20x64-E3E1DD?style=flat-square&labelColor=090909)](#build-and-test) [![Blood](https://img.shields.io/badge/blood-0.0.23-E8304A?style=flat-square&labelColor=090909)](https://blood-lang.org/) [![Lean](https://img.shields.io/badge/rules%20modelled%20in-Lean%204-E3E1DD?style=flat-square&labelColor=090909)](#what-lean-proves) [![License: MIT](https://img.shields.io/badge/license-MIT-E8304A?style=flat-square&labelColor=090909)](LICENSE)

[What it does](#what-it-will-do) • [Safety](#how-it-stays-safe) • [Lean](#what-lean-proves) • [Build](#build-and-test) • [How we work](#how-the-repository-works) • [License](#layout-license-and-credits)

<img src="docs/assets/window.png" alt="ezcleaner window from an earlier build, with sample data" width="400">

*An earlier build of the window, with sample data.*

</div>

> **No build deletes your files or changes a setting yet.** The window writes only its own 8 KiB journal in `LocalAppData`. There is no release. The window, scan, deletion engine and four settings are merged on `main`, but the engine and settings stay locked (`RELEASED = false`, `SETTINGS_UNLOCKED = false`).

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

Later: Windows.old, update leftovers, Delivery Optimization, memory dumps, the Recycle Bin, Prefetch and Windows Temp. Most need administrator rights or Windows' own cleanup tools, so they wait until they are tested on a virtual machine; drafts are in [docs/advanced.md](docs/advanced.md). Out of scope: Windows Error Reporting, registry cleaning, restore points and event logs.

## How it stays safe

These are the rules the engine must meet before it may delete anything. The engine is written and merged, but it stays locked. No build deletes your files or changes a setting yet; the window writes only its own 8 KiB journal in `LocalAppData`.

- Only listed folders are touched; anything else, and any doubt, is skipped.
- You see the list and confirm before anything is removed.
- Anything that changed or is in use is skipped.
- Nothing needs administrator rights.
- Settings go back to exactly what you had, unless something else changed them since.

The [full contract](docs/safety.md) has the details.

## What Lean proves

[Lean](https://lean-lang.org/) is a proof checker. We use it on a small model of the deletion rules: whatever is on the disk, and whatever changes while cleaning, the model only removes an item you saw, confirmed and that has not changed since.

It checks the model, not the Blood code or Windows. Tests cover that gap. Some cases still need a disposable virtual machine. The model is on `main` after review 0026.

| | What it covers today |
| --- | --- |
| Proven | In the model, only confirmed and unchanged items are removed, and undo restores the exact old value or refuses. |
| Tested | The age rule and the final yes or no, in Blood, on production `core`. |
| Assumed | Windows reports files truthfully, and the app passes that on correctly. |

<img src="docs/assets/rule.png" alt="" width="100%">

## Build and test

Requires Windows x64, Blood 0.0.23, Clang 16+ with `lld-link`, the Windows SDK, PowerShell 7 and `just` on PATH, plus Lean 4.37.1 through elan (only for `just check-all`).

```powershell
blood build app --dev -o target/ezcleaner.exe
just check-all
```

`blood build` makes the window. `just check-all` runs `blood check`, `blood lint`, `blood test`, the repository gates and the formal gate (`formal/gate`).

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
tools/       repository checks and integration
```

License: [MIT](LICENSE). Built with [Blood](https://blood-lang.org/) and its `pkg/ui`. Tweak research comes from [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil) (MIT), with sources in [docs/research/tweaks.md](docs/research/tweaks.md). The window uses the Anton and OpenMono fonts under the SIL Open Font License.

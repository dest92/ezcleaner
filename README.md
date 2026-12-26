# ezcleaner

A minimal Windows cleaner and optimizer, written in [Blood](https://blood-lang.org/) with its native UI.

**Status: early development.** There is no release. The window is on `feat/ui` and shows sample data; a read-only scan is on `feat/scan`. Nothing can delete anything yet.

<img src="docs/assets/window.png" alt="ezcleaner window with sample data" width="360">

*Sample data.*

## What it will do

The first version cleans regenerable files of the signed-in user, without elevation:

| Category | What it covers | Minimum age |
| --- | --- | --- |
| Temp | Everything under `%LOCALAPPDATA%\Temp`, one first-level group at a time | 7 days |
| Browser | Chrome and Edge `Cache_Data` | none |
| Discord | `%APPDATA%\Discord\GPUCache` | none |
| Shader | `%LOCALAPPDATA%\D3DSCache` | none |
| Thumbnails | `thumbcache_*.db` files directly in the Explorer folder | none |
| NuGet | `%LOCALAPPDATA%\NuGet\v3-cache`, off by default | none |

Deletion is permanent and the confirmation says so. Caches may need downloads or recompilation, and the graphics cache makes the first launch slower.

It also changes four settings of the current user and records how to restore each one:

- Show file name extensions.
- Show hidden items.
- Dark theme.
- Disable mouse acceleration.

Startup entries will be listed read-only at first; changing them waits for the `StartupApproved` format to be proved on a VM.

Later items include Windows.old, Windows Update leftovers, Delivery Optimization, memory dumps, the Recycle Bin, Prefetch and Windows Temp. They wait because they need elevation through a minimal helper, cleanup handlers whose scope must be tested on a disposable VM, or carry losses such as losing the option to roll back. They are drafts on `docs/safety`, not approved. Windows Error Reporting, registry cleaning, restore points and event logs are out of scope.

## How it stays safe

- **Skip is the default.** Only the exact folders above are targets. A name, link, personal folder, sync folder or failed check skips the entry.
- **Look, do not touch.** The scan reads attributes and listings only, never file contents. It shares everything and never follows a link or junction.
- **Show everything first.** The preview lists every item and every skipped item with its reason. A random 128-bit ticket binds the shown rows, the selection and the user; it expires after 15 minutes and works once.
- **Delete only what was checked.** Before each batch, the app checks the pending restart list, running owners and the clock. It reopens the verified parent chain and target, compares the file ID, size, times, attributes and link count with the scan, and deletes by handle. Any mismatch, busy file or running browser or Discord skips the folder. A Temp group is skipped if any one entry is recent, busy or skipped.
- **Record before acting.** Each intent is flushed to a per-user journal before the delete. After a crash, an intent without a result is reported as unknown and never replayed.
- **Undo is exact or refused.** Before a setting changes, its previous existence, type and bytes are saved. Undo writes only while the live value still matches what the app wrote, and restores the recorded bytes or reports the conflict. It never restarts Explorer.
- **Stop conditions.** An elevated token, a second instance, a journal failure or a clock that disagrees with the monotonic clock stops the whole run and names the condition.

The full contract is `docs/safety.md` on the `docs/safety` branch.

## What Lean proves

The Lean 4 model in `formal/` on the `docs/verification` branch describes the deletion policy and checks statements about it: a clean step changes only a slot present in the shown and confirmed scan, a used ticket cannot be used again, and an undo restores exactly the recorded bytes. Review 0007 (`docs/qa/review-0007-verification.md`, same branch) found six guard weakenings that still passed the proofs and drift from the safety contract, so the model and its Blood bridge are being corrected. Treat the results as provisional.

| | |
| --- | --- |
| Proven | For the model's own rules, a changed slot was shown and confirmed, only that slot changes, a used ticket stays dead, and undo returns the recorded bytes. Lean checks the model, not Blood, the compiler, NTFS or user intent. |
| Tested | Generated policy vectors and mutation tests cover an example policy in Blood, not production `core`; the Windows tests are specified, not written. |
| Assumed | Windows reports names, links, IDs, attributes, streams and times accurately; sharing and handle disposition behave as documented; a change after the final check can still be lost, and no test knows which files matter to a person. |

## Build and test

Requires Windows x64, Blood 0.0.23, Clang 16+ with `lld-link`, the Windows SDK, Python 3 and `just` on PATH.

```powershell
blood build app --dev -o target/ezcleaner.exe
just check-all
```

`blood build` currently produces the starter window. `just check-all` runs `blood check`, `blood lint`, `blood test` (3 tests pass) and the integration harness (11 tests, OK). The Lean checks are on `docs/verification` and are not wired into `just check-all` yet.

## How the repository works

- Work happens in a worktree per branch under `.worktrees/<slug>`, with one owner per file.
- Every bug and review finding becomes a deterministic eval in [regressions/](regressions/). Rules: [AGENTS.md](AGENTS.md) and [docs/rdd.md](docs/rdd.md).
- Another agent reviews an exact commit hash and records `Verdict: PASS` with `Reviewed-Commit: <hash>` in `docs/qa/`. Any later code change needs a new review.
- The Orchestrator integrates through [scripts/integrate.py](scripts/integrate.py), which checks the branch tip, the review hash, untouched evals and `just check-all` on the merged result. Roles: [docs/team.md](docs/team.md).

## Layout, license and credits

```
core/        pure rules, caps: []
platform/    Windows and file system access
app/         window, drawing and state
regressions/ deterministic evals
docs/        rules, research, specs and reviews
scripts/     integration checks
```

Branch-only work: `feat/scan` adds the read-only scan, `feat/ui` adds the six screens, textures, fonts and assets, `docs/safety` holds the contract and ADR, and `docs/verification` holds the Lean model.

License: [MIT](LICENSE). Built with [Blood](https://blood-lang.org/) and its `pkg/ui`. Tweak research comes from [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil) (MIT), with sources in [docs/research/tweaks.md](docs/research/tweaks.md). The window on `feat/ui` uses the Anton and OpenMono fonts under the SIL Open Font License.

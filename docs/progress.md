# Progress

## 2026-12-26: toolchain spike and harness

Verified on Windows 11 x86-64 with Blood 0.0.23 and LLVM 23.1.7:

- `pkg/ui` opens a native window: 1.3 MB executable, no measurable idle CPU over 3 s, 162 MB working set. Memory needs work.
- FFI reaches Win32 with `libs: ["shell32"]` (`SHQueryRecycleBinW`).
- `Fs.list` and `Fs.lstat` report an NTFS junction as `Symlink`; `Fs.remove_tree` removed the junction and left its target intact.
- `caps` are enforced: a dependency that needs `.Fs` is refused unless granted.

Next: research, safety contract, project skills and gates.

## 2026-12-26: proposal for `pkg/ui`, draw only what changed

On Windows every frame clears and draws the whole window: `win/d3d12_win.c` calls `ClearRenderTargetView` and sets a scissor as large as the window (lines 1645 to 1665). With the software renderer our page image alone costs 7 ms at 560x676, so a hover fade of one row costs 13 to 14 ms per frame, 23 ms at 1027x676 and 47 ms at 1920x1040.

- `commit` already knows the old and the new rectangle of each node. Their union, grown by shadows and focus rings, could be the scissor of the next frame, with the clear limited to it.
- With a flip swap chain each buffer lags behind, so the area has to join the ones of the last buffers, and `Present1` can take it as its dirty rectangle.
- Smaller steps that would also help: a pipeline without blending for opaque images, a crop for `View.image`, and running `draw` while the border of the window is dragged.

## 2026-12-26: two `blood build` in one workspace stop each other

Blood 0.0.23. When a second `blood build` starts in the same compiler store, one of the two ends with exit code 1 and `source was superseded by a newer owner (pid N, build)`, also when they build different programs. Once it was `the compiler store could not be read`. It only happens when something has to be compiled, so it looks random. A `blood check` next to a build did no harm.

`--slot NAME` gives a build its own store: 2.4 s the first time, 0.7 s after that. A build started inside a test must have one, because `check-all` builds the tools at the same time.

## 2026-12-26: merged state at 23d242a

Merged and reviewed (from `docs/qa`):

- Safety contract and architecture: review 0023 (PASS); later changes came in with the engine and settings reviews.
- Lean model and Blood gate: review 0026 (PASS).
- Read-only scan: review 0027 (PASS).
- Repository tools, gates and integration: review 0041 (PASS); later changes came in with the engine and settings reviews.
- Window and locked-engine wiring: reviews 0035 and 0047 (PASS).
- Deletion engine, merged locked by `RELEASED = false` in `platform/delete.blood`: reviews 0043, 0045 and 0046 (PASS).
- Four reversible settings, merged locked by `SETTINGS_UNLOCKED = false` in `platform/registry.blood`: reviews 0044 and 0050 (PASS).
- Supporting docs and research: reviews 0006, 0012, 0015, 0020 and 0025 (PASS).

No build deletes your files or changes a setting yet. The window writes only its own 8 KiB journal in `LocalAppData`.

Open:

- Settings tab: the Tune screen still shows `TODAVÍA NADA` (`app/draw.blood:254`); wiring the four settings is open on `feat/wire`.
- Test the settings writes in a virtual machine; no registry write has run and `SETTINGS_UNLOCKED` stays false until it passes.
- Memory on `feat/wire`: 60.9 MB on the first screen and 65.4 MB at peak, about 700 rows at 560x676, against the 60 MB goal in `docs/conventions.md`.
- The first real clean with the user's permission; `RELEASED` stays false until then.
- The disk view after v1.

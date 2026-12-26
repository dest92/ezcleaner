# ADR 0001 · Windows stack

Proposed for v1 · 2026-12-26

Use Blood 0.0.23, `pkg/ui` and a native Windows x64 executable. Build with
Clang 16+, `lld-link` and the Windows SDK. Pin the toolchain and package lock.
Blood checks capability grants and the [spike](../progress.md) reached Win32
and opened a native window. The compiler is pre-alpha. Check signatures and
compile small probes before relying on host behavior.

Keep Main unelevated. Reopen and compare previewed identities at clean time
so a 100,000-file scan needs handles only for the active walk. The
[junction and stream probes](../architecture.md#native-evidence) justify
handle-relative deletion. Accept the last-instant metadata or stream race
for user cleanup. Require isolation against weaker writers for elevated deletion.

Offer [Advanced](../safety.md#advanced) separately. Request UAC for one item
through a [small separate helper](../architecture.md#advanced-boundary) without
UI imports. The loader can resolve dependencies before application checks.
Disable Advanced unless the helper and all ancestors are admin-writable only.
Use approved in-process handlers for one volume, never `cleanmgr` or `StateFlags` writes.
Keep Win32 in platform and the finite policy in capability-free core for
Lean verification. No background service or network dependency.

## Rendering

Propose WARP software rendering by default. Budget **60 MB private memory**
for the idle v1 window. The Orchestrator measured three runs per mode with a
one-switch `pkg/ui` window on a hybrid AMD + NVIDIA PC.

| Mode | Working set | Private | Threads | Time to window |
| --- | --- | --- | --- | --- |
| GPU, both vendors' drivers loaded | 143–147 MB | 167–170 MB | 50 | 213–329 ms |
| WARP | 46–49 MB | 49 MB | 11 | 52–100 ms |

WARP left 11 MB for growth and used 0 ms CPU in the idle sample. Recheck
the budget with real rows. Scrolling and animation CPU remain unmeasured.

`win/d3d12_win.c` reads `BLOOD_UI_FORCE_WARP=1` via `GetEnvironmentVariableA`.
The app must set it before opening the window. An untested option is a
platform call to [SetEnvironmentVariableW](https://learn.microsoft.com/en-us/windows/win32/api/processenv/nf-processenv-setenvironmentvariablew)
at the start of `main`, before providing the window host. Verify renderer
selection from a fresh launch without a preset variable. Keep the change
process-local.

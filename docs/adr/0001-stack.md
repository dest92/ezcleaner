# ADR 0001 · Windows stack

Proposed for v1 · 2026-12-26

Use Blood 0.0.23, `pkg/ui` and a native Windows x64 executable. Build with
Clang 16+, `lld-link` and the Windows SDK. Pin the toolchain and package lock.
Blood checks capability grants and the [spike](../progress.md) reached Win32
and opened a native window. The compiler is pre-alpha. Check signatures and
compile small probes before relying on host behavior.

**v1 is unelevated only.** It cleans the user's own Temp and caches and changes
reversible per-user settings, as the [safety contract](../safety.md) says.
Elevated and Windows-managed cleanup waits in [advanced.md](../advanced.md)
until a disposable VM proves it. No helper, background service or network.

Reopen and compare the previewed objects at clean time, so a scan of 100,000
files does not hold 100,000 handles. Delete only through a verified handle
under pinned parents. The [probes](../architecture.md#native-evidence) show why
paths are not enough. Accept a last-instant stream or metadata change.

Keep Win32 in `platform` and the finite policy in capability-free `core`,
where Lean can model it.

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

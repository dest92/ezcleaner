---
name: safe-deletion
description: Use when changing or reviewing ezcleaner cleanup rules, filesystem traversal, preview confirmation, deletion or recovery on Windows.
---

# Safe deletion

- [ ] Map changes to [S01–S16](../../../docs/safety.md#required-evidence). Write failing regressions first. Use only MemFs, your own TempDir or `target/` fixtures, including link targets. Fake handlers and elevation.
- [ ] Keep [core decisions](../../../docs/architecture.md#decision-core) pure, total and aligned with Lean. Verify Blood signatures. Keep Win32 in platform.
- [ ] Keep Main unelevated. Require 7 days for Temp and exact cache roots. Reject redirects, personal trees, ambiguous names, links, ADS and cloud entries. Never hydrate.
- [ ] Close scan handles. Bind the displayed snapshot to one live ticket. Reopen by parent handle and compare identity, size, times and safety checks. Skip busy or changed items. Never recurse on delete.
- [ ] Keep Advanced unchecked and separate. Show the loss. Accept only category ID and ticket at the [elevation boundary](../../../docs/architecture.md#advanced-boundary). Recompute and reconfirm. Require S10 isolation or a scoped Windows mechanism. Never use `DownloadsFolder`.
- [ ] Flush intent first. Dispose only by verified handle or the approved Windows action. Journal each result. Stop on journal failure and never resume after a crash.
- [ ] Run `just check-all`. Hand off the exact SHA for independent [review](../../../docs/team.md).

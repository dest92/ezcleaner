---
name: safe-deletion
description: Use when changing or reviewing ezcleaner cleanup rules, filesystem traversal, preview confirmation, deletion or recovery on Windows.
---

# Safe deletion

- [ ] Map changes to [S01–S21](../../../docs/safety.md#required-evidence). Write failing regressions first. Use only MemFs, your own TempDir or `target/` fixtures, including link targets. Fake handlers and elevation.
- [ ] Keep [core decisions](../../../docs/architecture.md#decision-core) pure, total and aligned with Lean. Verify Blood signatures. Keep Win32 in platform.
- [ ] Keep Main unelevated and NuGet off by default. Check pending restarts, owning processes and both clocks. Skip the first-level Temp subtree for a busy or under-seven-day sibling.
- [ ] Reject redirects, personal trees, ambiguous names, links, ADS and cloud entries. Never hydrate. Bind chosen rules and rows to one ticket. Close scan handles.
- [ ] Reopen by held parent with directory-list access, sharing read/write only. Compare identity, size and times. Dispose only by verified handle. Never recurse on delete. Use closed skip reasons.
- [ ] Keep Advanced unchecked. Verify [helper and ancestors](../../../docs/architecture.md#advanced-boundary) before UAC. Pass only ID and ticket. Recompute and reconfirm the loss. Require S10 isolation for elevated engine work.
- [ ] Block Previous Windows on personal files or incomplete checks. Disclose Windows-managed scope. Use one volume in process. No WER, `DownloadsFolder`, `cleanmgr` or `StateFlags` writes.
- [ ] Flush all group intents before its first mutation. Journal results. Stop on journal failure and never resume after a crash.
- [ ] Run `just check-all`. Hand off the exact SHA for independent [review](../../../docs/team.md).

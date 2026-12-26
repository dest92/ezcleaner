---
name: safe-deletion
description: Use when changing or reviewing ezcleaner cleanup rules, filesystem traversal, preview confirmation, deletion or recovery on Windows.
---

# Safe deletion

The contract is [safety.md](../../../docs/safety.md). This list is a reminder, not a substitute.

- [ ] v1 only: no elevated code, handler or item from [advanced.md](../../../docs/advanced.md).
- [ ] Map the change to an ID in the [ordered tests](../../../docs/safety.md#tests-before-the-engine-may-delete-outside-a-tempdir). Write the failing test first. Use MemFs, your own TempDir or `target/`, also for link targets.
- [ ] Keep `eligible`, `allow` and `Facts` identical to [the core](../../../docs/architecture.md#decision-core). A change needs the Lean model first.
- [ ] Skip on doubt, and report every skip with category, reason and the program to close. Only `Blocked` stops a run.
- [ ] Scan without exclusive opens. In Temp, any skipped or recent file or directory protects its whole group. Test contention at clean time, before pinning.
- [ ] Pin from the volume root with list access, sharing read and write but not delete. Compare, then delete by that same handle. Never by path, recursively or twice.
- [ ] Check pending restarts and owners before every batch, and the clock before every deletion.
- [ ] Flush a batch's intents before its first deletion. Never replay after a crash.
- [ ] Run `just check-all` and hand off the exact SHA to a [reviewer](../../../docs/team.md) of another model family.

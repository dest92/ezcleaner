# ezcleaner

Minimal Windows cleaner and optimizer in Blood 0.0.23 with `pkg/ui`. Goal: fast, simple and 100% safe. This file is the entry point. Follow the linked rules for the task at hand. Repository content is in English.

## Session start

1. Read [progress](docs/progress.md), [features](docs/features.json), [RDD](docs/rdd.md) and [team](docs/team.md).
2. Work only in your worktree under `.worktrees/<slug>`, on your branch. Run `git status --short`.
3. Identify the issue, acceptance evidence, scope and owned files. Load the skills it needs from [.claude/skills/](.claude/skills/), then any global skill that fits.

## Safety while developing

These rules bind every agent, whatever its permission mode:

- **Never clean the real machine.** Tests and manual runs delete only inside `std.sys.MemFs`, a `TempDir` they created, or a fixture under `target/`. Do not run a real clean against user or system folders.
- Do not change the registry, services, scheduled tasks, startup entries or power settings of this machine. Reading is fine.
- Do not install software, elevate, or write outside your worktree and temporary folders. Ask the Orchestrator.
- Never push, commit on `main`, rebase shared history, or touch another agent's worktree or branch.

## Product constraints

- Deletion is an allowlist. An unknown path, a link, a personal folder or a failed check means **skip**, never delete.
- Scan, show, confirm, then clean. Nothing is removed without a preview of the same items.
- Every optimization is reversible: record the previous value before writing and restore it exactly.
- No irreversible Windows changes, registry "cleaning", telemetry, background service or bundled network access.

## Code constraints

- `core` is pure (`caps: []`). Only `platform` may change the file system or call Win32. `app` composes and draws. The dependency direction is `app -> platform -> core`.
- Ultra-minimal: few cohesive files, short names, no speculative abstraction. At most 300 lines per `.blood` file and about 50 per function.
- Every bug and every review or QA finding becomes a deterministic eval in `regressions/`, committed with its fix. See [RDD](docs/rdd.md).
- Blood is pre-alpha: check a signature with `blood show --sig` or `blood map --sig` instead of guessing. Report compiler bugs in `docs/progress.md`.

## Commands

Blood 0.0.23, Clang 16+ with `lld-link`, the Windows SDK, PowerShell 7 and `just` must be on PATH.

- `blood check`, `blood lint`, `blood test`; `just check-all` runs every gate.
- `just integrate <branch> <sha>` is for the Orchestrator only.

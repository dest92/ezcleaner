# Team

Claude Opus orchestrates through Herdr. Each agent gets one task, one branch and one worktree. An author never approves their own work.

| Role | Agent | Takes |
| --- | --- | --- |
| Orchestrator | Claude Opus | Assignment, integration, product decisions with the user |
| Architect, safety and hard problems | `codex --yolo` (gpt-6.3-astra), Opus, or `agy` Neon | Deletion engine, Win32, contracts, critical reviews |
| Implementer | Claude Sonnet or `agy` Helium | Scoped features, UI, tooling, skills |
| Researcher | `omp` (deepseek-v4.1-flash) | Sourced research |
| Reviewer and QA | `omp` or `agy` Helium; the Architect tier for anything that deletes | Reports in `docs/qa/` |

Reviews of `platform/` and of the deletion policy always go to a different model family than the author's.

---
name: qa-review-checklist
description: Use when reviewing or QA-ing another agent's ezcleaner branch, approving a spec, or writing a docs/qa report. Independently checks acceptance, safety and regression evidence and binds the verdict to an exact commit.
---

# Review and QA

You never review your own work. For `platform/` and the deletion policy the reviewer is a different model family from the author ([team](../../../docs/team.md)). The safety rules in [AGENTS.md](../../../AGENTS.md) bind you: never clean or change the real machine.

## Spec review (before code)

`docs/specs/fNNN-slug.md` follows the [template](../../../docs/specs/TEMPLATE.md): each acceptance criterion is observable and names its test; the Safety section says what could be deleted or changed by mistake and which test prevents it.

## Change review

1. Record `git rev-parse <branch>`: the commit you review. Read the spec and the issue in [features](../../../docs/features.json). Diff from `git merge-base main <branch>`. Only owned files changed.
2. Every acceptance criterion has a test committed red before the code.
3. Run `just check-all` on that commit; exercise the normal entry point and error paths. Note commands and exit codes.
4. Safety: deletion is an allowlist (unknown path, link, personal folder or failed check means skip); preview before clean, of the same items; optimizations record and restore the previous value; no irreversible change, telemetry, service or network.
5. Code: `core` stays `caps: []`; only `platform` writes files or calls Win32; `app -> platform -> core`; at most 300 lines per `.blood` file, about 50 per function.
6. Regressions: every bug and finding has an eval in `regressions/` committed with its fix. Confirm it fails before and passes after. Changed or removed evals carry `Regression-Change: <path> <reason>`.

## Report

Add `docs/qa/review-NNNN-slug.md` (4 digits; lowercase, digits and hyphens) on the branch and commit it. It must contain these two lines, each alone and unindented, with no other text or backticks on them:

```text
Verdict: PASS
Reviewed-Commit: <40 hex>
```

Use `Verdict: FAIL` for any open finding. Also record: findings with severity, file:line, reproduction and eval ID; commands and exit codes; environment; evidence still pending.

- `just integrate` reads the highest-numbered report changed on the branch: number yours above the previous ones.
- Any change outside `docs/qa/` after the reviewed commit voids the review.
- Never push or merge; the Orchestrator integrates.

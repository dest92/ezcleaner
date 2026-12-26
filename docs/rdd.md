# Regression-driven development

Work moves by evidence: a failing test first, a review bound to an exact commit, and an integration that compares hashes. Nothing depends on an agent remembering the rules.

## Cycle

1. **Issue.** The Orchestrator assigns a feature from [features.json](features.json) with owned files. Two active tasks never own the same file.
2. **Worktree.** `git worktree add .worktrees/<slug> -b <type>/<slug> main`. Worktrees live inside this repository folder and are ignored by Git.
3. **Spec.** Write `docs/specs/fNNN-slug.md` from the [template](specs/TEMPLATE.md). QA approves it before code.
4. **Red.** Commit one failing test per acceptance criterion. A bug starts as `regressions/<id>_<slug>_tests.blood`. A finding about guidance, with no production code to run, is closed by a compiled example or a named gate.
5. **Green.** Smallest complete change. Run `just check-all`.
6. **Hand off.** Report the full output of `git rev-parse HEAD`, the commands you ran and their results.
7. **Review.** Someone else reviews that commit and adds `docs/qa/review-NNNN-slug.md` with these two lines:

   ```text
   Verdict: PASS
   Reviewed-Commit: <40 hex>
   ```

   Any later change outside `docs/qa/` needs a new review.
8. **Integrate.** The Orchestrator runs `just integrate <branch> <tip-sha>`.

## What integration verifies

| Check | Prevents |
| --- | --- |
| Branch tip equals the given SHA | Landing commits added after the handoff |
| Latest report is PASS for a commit in the branch, with only QA files after it | Unreviewed code |
| `origin/main` equals local `main` before starting | Overwriting someone else's push |
| `main` did not change the same files since the branch point | Silent semantic conflicts |
| Every file on `main` below `regressions/`, the package manifest included, has the same blob hash in the candidate, or its reason in a `Regression-Change:` trailer | Weakened or deleted regressions |
| `just check-all` passes on the merged candidate in a clean worktree | Branches that pass alone and fail together |
| `main` moves by fast-forward to the tested commit, and the remote hash matches | Shipping something other than what was tested |

An intentional change to an eval needs a commit trailer: `Regression-Change: <path> <reason>`.

`.githooks` blocks commits on `main` and direct pushes to it. Never bypass hooks or force-push.

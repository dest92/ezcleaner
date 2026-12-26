Verdict: FAIL
Reviewed-Commit: 513b9e55454200b4a64a0987319b7d5e37322dfc

# Tools review 0040: confirmation of review 0038 F1

Scope: `chore/gates` at `513b9e55454200b4a64a0987319b7d5e37322dfc`, diff
from `49bb777158b4fa0c3847addb747c2076eb5232e2`. Work was in a throwaway
repository under `F:/Trabajo/ezcleaner/.worktrees/_scratch/review-tools-9/` with
a local bare origin; no real repository push, no real clean. Scratch files were
removed after the checks.

## Finding

### F1 (High) - The missing trailer is still not recognized: first integration is refused

`git diff 49bb777 513b9e55454200b4a64a0987319b7d5e37322dfc` contains only
`AGENTS.md` and `docs/rdd.md`, and both changed sentences are true:
`AGENTS.md:36` now names PowerShell 7 (needed by `justfile`'s `pwsh.exe` shell),
and `docs/rdd.md:31` now says every file below `regressions/`, including the
package manifest, must keep its blob or have its reason in a
`Regression-Change:` trailer, matching `tools/integrate.blood`'s
`is_protected_regression` and `verify_regressions`.

However, commit `513b9e55454200b4a64a0987319b7d5e37322dfc` puts the intended
trailer in a middle paragraph separated by a blank line from `Co-Authored-By`:

```text
docs: say what integration protects and name PowerShell 7

Regression-Change: regressions/package.blood the platform test dependency loses the Env capability, which platform no longer has

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
```

`git interpret-trailers --parse` returns only `Co-Authored-By`, not
`Regression-Change`. `tools/integrate.blood:49-70`
(`regression_change_trailers`) scans only the final nonblank paragraph
(lines 52-59), so for this commit `allowed` is empty and
`verify_regressions` refuses the manifest change.

Reproduction of the documented first integration in a throwaway repository:

1. Seed `main` at `c4361d59ba299542185e3185579f9a49d59c6be3` (it still contains
   `scripts/integrate.py`) and a `chore/gates` branch at the real tip
   `513b9e55454200b4a64a0987319b7d5e37322dfc` plus a temporary report commit
   `docs/qa/review-0040-tools.md` with PASS lines for
   `513b9e55454200b4a64a0987319b7d5e37322dfc` (fixture only).
2. Build `ezt.exe` from that branch with
   `sh _briefs/heavy.sh blood build tools.main -o target/tools/ezt.exe`.
3. From the clean `main` checkout run
   `./target/tools/ezt.exe integrate chore/gates <branch-tip>`.

Result: exit 1, stderr

```text
refused: regressions/package.blood: regression eval changed without a 'Regression-Change: <path> <reason>' trailer (at least 2 words).
```

Local `main` and `origin/main` stayed
`c4361d59ba299542185e3185579f9a49d59c6be3`; no candidate worktree remained.
This fails the required first integration.

Control proving the cause: the identical fixture with the same
`Regression-Change:` line placed in the review commit's final trailer
paragraph (no blank line before the sign-off) exited 0:
`main=e7fa16170ad4ef9d56b642c0ca94fbb8b9a6fb7d verified`; local and remote
`main` matched, `scripts/integrate.py` was removed, and `tools/integrate.blood`
was present. The control was only in the throwaway fixture, not on the branch.

Fix: put `Regression-Change:` in the same contiguous final trailer block as
`Co-Authored-By` (or otherwise make the commit message a valid trailer block)
and obtain a fresh review for the resulting tip; alternatively teach
`regression_change_trailers` to accept a trailing trailer block after a
sign-off block while keeping the existing rejection of body mentions, with
tests. Do not weaken regression protection or rely on the report commit to
carry the trailer.

## Passing checks

- `git diff 49bb777 513b9e55454200b4a64a0987319b7d5e37322dfc --stat`: only
  `AGENTS.md` and `docs/rdd.md` changed (2 insertions, 2 deletions); both
  sentences are true.
- `sh F:/Trabajo/ezcleaner/.worktrees/_briefs/heavy.sh just check-all` in the
  gates worktree at `513b9e55454200b4a64a0987319b7d5e37322dfc`: exit 0
  (53.44 s). `blood check` ok, `blood lint` ok, all ten repository gates OK,
  `blood test` `picked=225 passed=225 failed=0`, and formal gate
  `picked=4 passed=4 failed=0`.
- `blood test tools` also passed earlier (`picked=36 passed=36`), including the
  integration tests; the failure above is the real tip's commit-message shape,
  not a unit-test regression.

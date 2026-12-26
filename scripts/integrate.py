"""Hash-verified integration into main (Python 3, stdlib only). See docs/rdd.md.

The reviewed commit, the merged tree and the pushed ref are compared by hash, so work
that nobody reviewed, or that would overwrite another agent's commit, never lands.
"""

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHA = re.compile(r"[0-9a-f]{40}")
REGRESSION = re.compile(r"^regressions/.+_tests\.blood$")
GATE = ["just", "check-all"]


class Refused(Exception):
    """Integration stopped before main changed."""


def git(root, *args, check=True):
    run = subprocess.run(["git", *args], cwd=root, capture_output=True, text=True, encoding="utf-8")
    if check and run.returncode:
        raise Refused(f"git {' '.join(args)}: {(run.stderr or run.stdout).strip()}")
    return run.stdout.strip()


def changed(root, old, new):
    return set(git(root, "diff", "--no-renames", "--name-only", old, new).splitlines())


def blobs(root, commit):
    """Map every regression eval in `commit` to its blob hash."""
    found = {}
    for line in git(root, "ls-tree", "-r", commit, "--", "regressions").splitlines():
        meta, path = line.split("\t", 1)
        if REGRESSION.match(path):
            found[path] = meta.split()[2]
    return found


def verify_review(root, base, head):
    """A PASS report must name the exact commit; only QA reports may follow it."""
    reports = [p for p in changed(root, base, head) if re.match(r"^docs/qa/review-\d{4}-[a-z0-9-]+\.md$", p)]
    for path in sorted(reports, reverse=True):
        text = git(root, "show", f"{head}:{path}", check=False)
        verdict = re.search(r"^Verdict: (PASS|FAIL)$", text, re.MULTILINE)
        commit = re.search(r"^Reviewed-Commit: ([0-9a-f]{40})$", text, re.MULTILINE)
        if not verdict or not commit:
            raise Refused(f"{path}: needs 'Verdict: PASS|FAIL' and 'Reviewed-Commit: <40 hex>'.")
        if verdict[1] != "PASS":
            raise Refused(f"{path}: latest verdict is FAIL.")
        reviewed = commit[1]
        if git(root, "merge-base", reviewed, head, check=False) != reviewed:
            raise Refused(f"{path}: reviewed commit {reviewed} is not in the branch.")
        extra = {p for p in changed(root, reviewed, head) if not p.startswith("docs/qa/")}
        if extra:
            raise Refused(f"unreviewed changes after {reviewed[:12]}: {', '.join(sorted(extra))}")
        return reviewed
    raise Refused("no docs/qa/review-NNNN-<slug>.md report in the branch.")


def verify_regressions(root, main, base, head, candidate):
    """No eval may disappear or change unless a commit says why."""
    log = git(root, "log", "--format=%B", f"{base}..{head}")
    allowed = set(re.findall(r"^Regression-Change: (\S+) \S+.*$", log, re.MULTILINE))
    after = blobs(root, candidate)
    for path, blob in blobs(root, main).items():
        if after.get(path) != blob and path not in allowed:
            state = "changed" if path in after else "deleted"
            raise Refused(f"{path}: regression eval {state} without a 'Regression-Change: <path> <reason>' trailer.")


def integrate(root, branch, head, gate=None, push=True):
    root = Path(root)
    gate = GATE if gate is None else gate
    if not SHA.fullmatch(head):
        raise Refused("pass the full 40-character reviewed branch tip.")
    if git(root, "symbolic-ref", "--short", "HEAD") != "main":
        raise Refused("run from the main checkout.")
    if git(root, "status", "--porcelain"):
        raise Refused("the main checkout is not clean.")
    if git(root, "rev-parse", f"refs/heads/{branch}") != head:
        raise Refused(f"{branch} moved: its tip is not {head}.")
    main = git(root, "rev-parse", "refs/heads/main")
    if push:
        git(root, "fetch", "origin", "main")
        if git(root, "rev-parse", "FETCH_HEAD") != main:
            raise Refused("origin/main and local main differ; reconcile them first.")
    base = git(root, "merge-base", main, head)
    if base == head:
        raise Refused(f"{branch} is already integrated.")
    verify_review(root, base, head)
    overlap = changed(root, base, main) & changed(root, base, head)
    if overlap:
        raise Refused(f"main changed the same files; merge main and re-review: {', '.join(sorted(overlap))}")

    work = root / ".worktrees" / "_candidate"
    if work.exists():
        raise Refused(f"{work} exists; another integration is running or was interrupted.")
    git(root, "worktree", "add", "--detach", str(work), main)
    try:
        git(work, "merge", "--no-ff", "-m", f"Merge branch '{branch}'\n\nReviewed-Tip: {head}", head)
        candidate = git(work, "rev-parse", "HEAD")
        verify_regressions(root, main, base, head, candidate)
        if subprocess.run(gate, cwd=work, shell=False).returncode:
            raise Refused("the gate failed on the merged candidate.")
        if git(work, "status", "--porcelain", "--untracked-files=no") or git(work, "rev-parse", "HEAD") != candidate:
            raise Refused("the gate modified the candidate.")
    finally:
        git(root, "worktree", "remove", "--force", str(work), check=False)
        shutil.rmtree(work, ignore_errors=True)
        git(root, "worktree", "prune", check=False)

    if git(root, "rev-parse", "refs/heads/main") != main or git(root, "rev-parse", f"refs/heads/{branch}") != head:
        raise Refused("main or the branch moved during the gate; run it again.")
    git(root, "merge", "--ff-only", candidate)
    if git(root, "rev-parse", "HEAD") != candidate:
        raise Refused("main is not the verified candidate.")
    if push:
        git(root, "-c", "ezcleaner.integrating=true", "push", "origin", f"{candidate}:refs/heads/main")
        remote = git(root, "ls-remote", "origin", "refs/heads/main").split()[0]
        if remote != candidate:
            raise Refused(f"pushed {candidate} but origin/main is {remote}.")
    return candidate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("branch")
    parser.add_argument("head", help="full SHA of the reviewed branch tip")
    parser.add_argument("--no-push", action="store_true")
    args = parser.parse_args()
    try:
        done = integrate(ROOT, args.branch, args.head, push=not args.no_push)
    except Refused as why:
        print(f"refused: {why}", file=sys.stderr)
        return 1
    print(f"main={done} verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

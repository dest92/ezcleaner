"""Evals for scripts/integrate.py on throwaway repositories. No network."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import integrate as it

PASS = [sys.executable, "-c", "pass"]
FAIL = [sys.executable, "-c", "raise SystemExit(1)"]
EVAL = "regressions/q0001_x_tests.blood"


class Integrate(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name) / "repo"
        origin = Path(self.tmp.name) / "origin.git"
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(origin)], check=True)
        subprocess.run(["git", "init", "-q", "-b", "main", str(self.root)], check=True)
        for key, value in {"user.name": "t", "user.email": "t@example.invalid", "core.autocrlf": "false",
                           "commit.gpgsign": "false", "core.hooksPath": "none"}.items():
            self.git("config", key, value)
        self.write(".gitignore", "/.worktrees/\n")
        self.write(EVAL, "one\n")
        self.commit("base")
        self.git("remote", "add", "origin", str(origin))
        self.git("push", "-q", "origin", "main")

    def git(self, *args):
        return it.git(self.root, *args)

    def write(self, path, text):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8", newline="\n")

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", message)
        return self.git("rev-parse", "HEAD")

    def branch(self, files, message="work", verdict="PASS", after=None):
        """Create feat/x with a review; leave main checked out. Returns the tip."""
        self.git("checkout", "-q", "-b", "feat/x")
        for path, text in files.items():
            (self.root / path).unlink() if text is None else self.write(path, text)
        reviewed = self.commit(message)
        if verdict:
            self.write("docs/qa/review-0001-x.md", f"Verdict: {verdict}\nReviewed-Commit: {reviewed}\n")
            self.commit("review")
        for path, text in (after or {}).items():
            self.write(path, text)
            self.commit("late")
        tip = self.git("rev-parse", "HEAD")
        self.git("checkout", "-q", "main")
        return tip

    def refused(self, pattern, tip, gate=PASS):
        before = self.git("rev-parse", "main")
        with self.assertRaisesRegex(it.Refused, pattern):
            it.integrate(self.root, "feat/x", tip, gate=gate)
        self.assertEqual(self.git("rev-parse", "main"), before)
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/main").split()[0], before)
        self.assertFalse((self.root / ".worktrees" / "_candidate").exists())

    def test_reviewed_branch_lands_and_remote_matches(self):
        done = it.integrate(self.root, "feat/x", self.branch({"a.txt": "a"}), gate=PASS)
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/main").split()[0], done)
        self.assertTrue((self.root / "a.txt").exists())

    def test_missing_review(self):
        self.refused("no docs/qa", self.branch({"a.txt": "a"}, verdict=None))

    def test_failed_review(self):
        self.refused("FAIL", self.branch({"a.txt": "a"}, verdict="FAIL"))

    def test_change_after_review(self):
        self.refused("unreviewed", self.branch({"a.txt": "a"}, after={"b.txt": "b"}))

    def test_moved_branch(self):
        self.branch({"a.txt": "a"})
        self.refused("moved", self.git("rev-parse", "main"))

    def test_failing_gate(self):
        self.refused("gate failed", self.branch({"a.txt": "a"}), gate=FAIL)

    def test_deleted_regression(self):
        self.refused("deleted", self.branch({EVAL: None, "a.txt": "a"}))

    def test_edited_regression(self):
        self.refused("changed", self.branch({EVAL: "weaker\n"}))

    def test_edited_regression_with_reason(self):
        tip = self.branch({EVAL: "two\n"}, message=f"fix: x\n\nRegression-Change: {EVAL} rule changed in F002")
        it.integrate(self.root, "feat/x", tip, gate=PASS)

    def test_overlapping_main(self):
        tip = self.branch({"a.txt": "a"})
        self.write("a.txt", "other agent")
        self.commit("other")
        self.git("push", "-q", "origin", "main")
        self.refused("same files", tip)

    def test_unpushed_or_foreign_main(self):
        tip = self.branch({"a.txt": "a"})
        self.write("z.txt", "z")
        self.commit("local only")
        with self.assertRaisesRegex(it.Refused, "differ"):
            it.integrate(self.root, "feat/x", tip, gate=PASS)


if __name__ == "__main__":
    unittest.main()

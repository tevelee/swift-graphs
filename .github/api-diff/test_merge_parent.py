import os
import subprocess
import tempfile
import unittest
from pathlib import Path


class MergeParentTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

        self.git("init", "-q")
        tree = self.git("mktree")
        self.old = self.git("commit-tree", tree, "-m", "Original base")
        self.head = self.git("commit-tree", tree, "-p", self.old, "-m", "PR")
        self.base = self.git("commit-tree", tree, "-p", self.old, "-m", "Updated base")
        self.merge = self.git("commit-tree", tree, "-p", self.base, "-p", self.head, "-m", "PR merge")
        self.git("update-ref", "HEAD", self.merge)

    def git(self, *args):
        return subprocess.check_output(
            ["git", "-c", "user.name=CI", "-c", "user.email=ci@example.org", *args],
            cwd=self.root, text=True, input="",
        ).strip()

    def resolve(self, merge, head, depth=2):
        checkout = self.root / "checkout"
        subprocess.run(["git", "clone", "-q", "--depth", str(depth), self.root.as_uri(), checkout], check=True)
        return subprocess.run(
            ["bash", Path(__file__).resolve().with_name("merge-parent")], cwd=checkout,
            env=dict(os.environ, GITHUB_SHA=merge, PR_HEAD=head), text=True, capture_output=True,
        )

    def test_depth_two_checkout_uses_the_actual_merge_parent(self):
        result = self.resolve(self.merge, self.head)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), self.base)

    def test_rejects_another_checkout(self):
        self.assertEqual(self.resolve(self.old, self.head).returncode, 1)

    def test_rejects_another_pr_head(self):
        self.assertEqual(self.resolve(self.merge, self.old).returncode, 1)

    def test_rejects_missing_parents(self):
        self.assertEqual(self.resolve(self.merge, self.head, depth=1).returncode, 1)

    def test_rejects_extra_parents(self):
        tree = self.git("mktree")
        extra = self.git("commit-tree", tree, "-m", "Unrelated")
        merge = self.git("commit-tree", tree, "-p", self.base, "-p", self.head, "-p", extra, "-m", "Octopus")
        self.git("update-ref", "HEAD", merge)
        self.assertEqual(self.resolve(merge, self.head).returncode, 1)

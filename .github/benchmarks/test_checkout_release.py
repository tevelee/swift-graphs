from pathlib import Path
import subprocess
import tempfile
import unittest

from checkout_release import checkout


class CheckoutReleaseTests(unittest.TestCase):
    def test_only_version_tags_in_the_selected_history_can_run(self):
        with tempfile.TemporaryDirectory() as root:
            head = Path(root) / "head"
            base = Path(root) / "base"

            def git(*args):
                return subprocess.check_output(
                    ["git", "-c", "user.name=Test", "-c", "user.email=test@example.com",
                     "-c", "commit.gpgSign=false", *args], cwd=head, text=True).strip()

            head.mkdir()
            git("init", "-q")
            git("commit", "--allow-empty", "-m", "baseline")
            baseline = git("rev-parse", "HEAD")
            git("tag", "-a", "v1.0.0", "-m", "fixture")
            git("commit", "--allow-empty", "-m", "unrelated")
            git("tag", "1.1.0")
            git("checkout", "--detach", "-q", baseline)
            git("commit", "--allow-empty", "-m", "candidate")

            for tag in ("1.1.0", "HEAD", "v1.0.0^{}", "0.9.0"):
                with self.subTest(tag=tag), self.assertRaises((ValueError, subprocess.CalledProcessError)):
                    checkout(head, tag, base)
                self.assertFalse(base.exists())

            checkout(head, "v1.0.0", base)
            self.assertEqual(git("-C", str(base), "rev-parse", "HEAD"), baseline)

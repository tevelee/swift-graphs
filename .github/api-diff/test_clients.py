import os
import subprocess
import tempfile
import unittest
from pathlib import Path

from client_fixture import client_log


RUNNER = Path(__file__).resolve().parents[2] / "Verification/Compatibility/check-clients"


class ClientRunnerTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.release = self.root / "published"
        self.candidate = self.root / "proposed"
        self.release.mkdir()
        self.candidate.mkdir()
        swift = self.root / "swift"
        swift.write_text("""#!/bin/sh
echo "$*" >> "$COMMANDS"
case "$*" in
    */release/Client*) printf '%s\\n' "$RELEASE_OUTPUT"; exit "$RELEASE_EXIT" ;;
    */candidate/Client*) printf '%s\\n' "$CANDIDATE_OUTPUT"; exit "$CANDIDATE_EXIT" ;;
    *) exit 2 ;;
esac
""")
        swift.chmod(0o755)

    def run_clients(self, trait, release, candidate, release_exit=0, candidate_exit=0, saved=None, tag="0.12.0", diagrams=False):
        env = dict(os.environ, PATH=str(self.root) + os.pathsep + os.environ["PATH"], CLIENT_RESULTS=str(self.root),
                   RELEASE_TAG=tag, REQUIRE_DIAGRAMS=str(int(diagrams)), COMMANDS=str(self.root / "commands"), RELEASE_OUTPUT=release, CANDIDATE_OUTPUT=candidate,
                   RELEASE_EXIT=str(release_exit), CANDIDATE_EXIT=str(candidate_exit))
        if saved is not None:
            env["SAVED_RELEASE_LOG"] = str(saved)
        return subprocess.run([RUNNER, self.release, self.candidate, trait], env=env, text=True, capture_output=True)

    def test_requires_separate_checkouts_even_through_symlinks(self):
        self.candidate.rmdir()
        self.candidate.symlink_to(self.release, target_is_directory=True)
        passed = client_log("core")
        result = self.run_clients("core", passed, passed)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("separate", result.stderr)
        self.assertNotIn(passed, result.stdout)

    def test_only_the_release_sees_its_version(self):
        passed = client_log("core")
        for tag in ("0.12.0", "v0.12.0"):
            with self.subTest(tag=tag):
                (self.root / "commands").unlink(missing_ok=True)
                self.assertEqual(self.run_clients("core", passed, passed, tag=tag).returncode, 0)
                release, candidate = (self.root / "commands").read_text().splitlines()
                self.assertIn("-DRELEASED_0_12_0 ", release)
                self.assertNotIn("RELEASED", candidate)

    def test_requires_the_version_of_the_release(self):
        passed = client_log("core")
        for tag in ("", "main", "0.12"):
            with self.subTest(tag=tag):
                result = self.run_clients("core", passed, passed, tag=tag)
                self.assertEqual(result.returncode, 2)
                self.assertIn("RELEASE_TAG", result.stderr)

    def test_failed_rerun_cannot_leave_a_reusable_comparison(self):
        passed = client_log("core")
        other = self.root / "full-release.log"
        other.write_text("Full client passed\n")
        logs = [self.root / f"core-{side}.log" for side in ("release", "candidate")]
        for failure in (dict(release_exit=1), dict(candidate_exit=1)):
            with self.subTest(failure=failure):
                self.assertEqual(self.run_clients("core", passed, passed).returncode, 0)
                for log in logs:
                    self.assertEqual(log.read_text(), passed + "\n")
                result = self.run_clients("core", passed, passed, **failure)
                self.assertNotEqual(result.returncode, 0)
                for log in logs:
                    self.assertFalse(log.exists(), log)
                self.assertEqual(other.read_text(), "Full client passed\n")

    def test_saved_release_log_replaces_only_the_release_run(self):
        passed = client_log("core")
        saved = self.root / "saved" / "core.log"
        self.assertNotEqual(self.run_clients("core", passed, passed, candidate_exit=1, saved=saved).returncode, 0)
        self.assertFalse(saved.exists())
        self.assertEqual(self.run_clients("core", passed, passed, saved=saved).returncode, 0)
        self.assertEqual(saved.read_text(), passed + "\n")

        # The release client would fail now, so a pass proves that it did not run.
        result = self.run_clients("core", "", passed, release_exit=1, saved=saved)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.root / "core-release.log").read_text(), passed + "\n")
        self.assertNotEqual(self.run_clients("core", passed, passed, candidate_exit=1, saved=saved).returncode, 0)
        self.assertNotEqual(self.run_clients("core", passed, "Core client passed", saved=saved).returncode, 0)

    def test_requires_requested_configuration_on_both_sides(self):
        for trait in ("core", "default", "full"):
            with self.subTest(trait=trait):
                passed = client_log(trait)
                result = self.run_clients(trait, passed, passed)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout.count(passed), 2)
                other = "Core client passed" if trait == "full" else "Full client passed"
                for side, left, right in [("release", other, passed), ("candidate", passed, other)]:
                    result = self.run_clients(trait, left, right)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(f"{trait}-{side}.log", result.stderr)

    def test_skipped_or_malformed_checks_are_not_published(self):
        passed = client_log("core")
        marker = "Verified observedRoutes()\n"
        for replacement in ("", marker * 2, r"Verified \(#function)" + "\n"):
            broken = passed.replace(marker, replacement)
            for left, right in ((passed, broken), (broken, passed), (broken, broken)):
                with self.subTest(replacement=replacement, left=left, right=right):
                    result = self.run_clients("core", left, right)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertFalse(list(self.root.glob("core-*.log")))

    def test_both_clients_must_exercise_reviewed_calls(self):
        for name in ("savedTies", "boundRoutes", "pricedFlows", "partitionClusters", "diagramArrowheads"):
            with self.subTest(name=name):
                incomplete = client_log("core").replace(f"Verified {name}()\n", "")
                result = self.run_clients("core", incomplete, incomplete)
                self.assertNotEqual(result.returncode, 0)
                self.assertFalse(list(self.root.glob("core-*.log")))

    def test_diagram_job_requires_both_swiftui_calls_in_both_clients(self):
        ordinary = client_log("default")
        markers = ["Verified swiftUIArrowheads()\n", "Verified swiftUIClusters()\n"]
        passed = "".join(markers) + ordinary
        self.assertEqual(self.run_clients("default", passed, passed, diagrams=True).returncode, 0)
        for marker in markers:
            skipped = passed.replace(marker, "")
            for left, right in ((passed, skipped), (skipped, passed), (skipped, skipped)):
                result = self.run_clients("default", left, right, diagrams=True)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(marker.split()[1][:-2], result.stderr)

    def test_missing_completion_rejects_the_comparison(self):
        passed = client_log("core")
        self.assertNotEqual(self.run_clients("core", passed, "Verified searchFactories()").returncode, 0)


if __name__ == "__main__":
    unittest.main()

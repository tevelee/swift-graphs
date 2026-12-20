import os
import subprocess
import tempfile
import unittest
from pathlib import Path


RUNNER = Path(__file__).resolve().parents[2] / "Verification/Compatibility/check-clients"


class ClientRunnerTests(unittest.TestCase):
    def run_clients(self, trait, release, candidate, exit_code=0):
        with tempfile.TemporaryDirectory() as work:
            swift = Path(work) / "swift"
            swift.write_text("""#!/bin/sh
case "$*" in
    */release/Client*) printf '%s\\n' "$RELEASE_OUTPUT" ;;
    */candidate/Client*) printf '%s\\n' "$CANDIDATE_OUTPUT" ;;
    *) exit 2 ;;
esac
exit "$SWIFT_EXIT"
""")
            swift.chmod(0o755)
            env = dict(os.environ, PATH=work + os.pathsep + os.environ["PATH"], CLIENT_RESULTS=work,
                       RELEASE_OUTPUT=release, CANDIDATE_OUTPUT=candidate, SWIFT_EXIT=str(exit_code))
            return subprocess.run([RUNNER, work, work, trait], env=env, text=True, capture_output=True)

    def test_requires_requested_configuration_on_both_sides(self):
        for trait in ("core", "default", "full"):
            with self.subTest(trait=trait):
                passed = f"Verified searchFactories()\n{trait.title()} client passed"
                result = self.run_clients(trait, passed, passed)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout.count(passed), 2)
                other = "Core client passed" if trait == "full" else "Full client passed"
                for side, left, right in [("release", other, passed), ("candidate", passed, other)]:
                    result = self.run_clients(trait, left, right)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(f"{trait}-{side}.log", result.stderr)

    def test_missing_completion_or_failed_process_rejects_the_comparison(self):
        passed = "Core client passed"
        self.assertNotEqual(self.run_clients("core", passed, "Verified searchFactories()").returncode, 0)
        self.assertNotEqual(self.run_clients("core", passed, passed, exit_code=1).returncode, 0)


if __name__ == "__main__":
    unittest.main()

import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import api_diff
import snapshots


class SnapshotTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def test_macos_extraction_uses_the_selected_compiler_target(self):
        triple = "x86_64-apple-macosx27.0"
        sdk = self.root / "MacOSX.sdk"

        def output(command, text):
            if command == ["xcrun", "--show-sdk-path"]:
                return str(sdk)
            self.assertEqual(command, ["xcrun", "swiftc", "-print-target-info"])
            return json.dumps({"target": {"triple": triple}})

        with patch("api_diff.sys", platform="darwin"), patch("api_diff.subprocess.check_output", side_effect=output):
            self.assertEqual(api_diff.target_flags(), ["-sdk", sdk.resolve(), "-target", triple])

    def test_existing_build_needs_no_swift_build(self):
        with patch("api_diff.subprocess.run") as run, patch("api_diff.target_flags", return_value=[]), \
                patch("api_diff.modules", return_value=Path("Modules")), \
                patch("api_diff.diagnose") as diagnose:
            api_diff.snapshot(self.root, self.root / "out")
        self.assertEqual(run.call_count, 1)
        self.assertIn("swift-symbolgraph-extract", run.call_args.args[0])
        self.assertIn("-dump-sdk", diagnose.call_args.args)

    def test_only_exact_and_intact_baselines_are_reused(self):
        def generate(package, directory, traits, module):
            directory.mkdir()
            (directory / f"{module}.symbols.json").write_text("{}")
            (directory / "Graphs@Swift.symbols.json").write_text("{}")
            (directory / "baseline.json").write_text("{}")

        cache = self.root / "cache"
        with patch("api_diff.snapshot", side_effect=generate) as build:
            self.assertFalse(snapshots.valid(cache, "base-default"))
            snapshots.save(self.root, cache, "base-default", [])
            self.assertTrue(snapshots.valid(cache, "base-default"))
            self.assertFalse(snapshots.valid(cache, "base-default", "GraphsSwiftUI"))
            self.assertFalse(snapshots.valid(cache, "base-full"))
            self.assertFalse(snapshots.valid(cache, "other-default"))
            (cache / "Graphs@Swift.symbols.json").unlink()
            self.assertFalse(snapshots.valid(cache, "base-default"))
            snapshots.save(self.root, cache, "base-default", [])
            (cache / "baseline.json").write_text("corrupt")
            self.assertFalse(snapshots.valid(cache, "base-default"))
            self.assertEqual(build.call_count, 2)

    def test_hit_reuses_the_test_module_and_both_trait_results(self):
        for trait in ["default", "full"]:
            with patch("snapshots.valid", return_value=True), patch("api_diff.snapshot") as extract, \
                    patch("api_diff.compare_snapshots", return_value=([("G", "", "func f()")], [], {"New graph methods": ["f"]})):
                snapshots.run(trait, "key", "base", self.root, False)
                extract.assert_called_once()
                self.assertIsNone(extract.call_args.args[2])
        results = snapshots.load(self.root)
        self.assertIn("Default and all traits", api_diff.render(results))
        self.assertIn("**New graph methods** · 1 — `f`", api_diff.render(results))

    def test_missing_or_mismatched_trait_cannot_report_clean(self):
        self.assertRaises(FileNotFoundError, snapshots.load, self.root)
        for trait in ["default", "full"]:
            (self.root / (trait + ".json")).write_text(json.dumps({"trait": "default", "edits": [], "warnings": []}))
        self.assertRaises(ValueError, snapshots.load, self.root)


if __name__ == "__main__":
    unittest.main()

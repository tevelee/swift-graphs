import json
from pathlib import Path
import tempfile
import unittest

from prepare_base import prepare_base


class PrepareBaseTests(unittest.TestCase):
    def test_removed_library_dependency_stays_pinned_only_in_base(self):
        with tempfile.TemporaryDirectory() as root:
            base = Path(root) / "base"
            head = Path(root) / "head"
            algorithms = {"identity": "swift-algorithms", "state": {"version": "1.2.1"}}
            previous = {"identity": "benchmark", "state": {"version": "1.32.0"}}
            current = {"identity": "benchmark", "state": {"version": "1.33.0"}}
            for directory, pins in [(base, [previous, algorithms]), (head, [current])]:
                directory.mkdir()
                (directory / "Package.swift").write_text(directory.name)
                (directory / "Package.resolved").write_text(json.dumps({"pins": pins}))

            prepare_base(base, head)

            self.assertEqual((base / "Package.swift").read_text(), "head")
            self.assertCountEqual(json.loads((base / "Package.resolved").read_text())["pins"], [current, algorithms])
            self.assertEqual(json.loads((head / "Package.resolved").read_text())["pins"], [current])

    def test_only_the_unlocked_010_release_can_use_its_historical_pin(self):
        with tempfile.TemporaryDirectory() as root:
            base, head = Path(root) / "base", Path(root) / "head"
            base.mkdir()
            head.mkdir()
            (head / "Package.swift").write_text("manifest")
            pin = {"identity": "benchmark", "state": {"version": "1.33.0"}}
            (head / "Package.resolved").write_text(json.dumps({"pins": [pin]}))
            with self.assertRaises(FileNotFoundError):
                prepare_base(base, head, "0.11.0")
            prepare_base(base, head, "0.10.0")
            pins = json.loads((base / "Package.resolved").read_text())["pins"]
            self.assertEqual(pins[0], pin)
            self.assertEqual(pins[1]["identity"], "swift-algorithms")
            self.assertEqual(pins[1]["state"]["version"], "1.2.1")

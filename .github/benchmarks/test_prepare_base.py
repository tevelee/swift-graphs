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

import hashlib
import json
from pathlib import Path
import tempfile
from unittest.mock import patch
import unittest

import api_diff
from links import DiffLinks, location


class LinkTests(unittest.TestCase):
    def setUp(self):
        self.path = "Sources/Graphs/Some File.swift"
        self.url = "https://github.com/owner/repo"
        self.links = DiffLinks(self.url, 38, "base", "merge", "head", f"""diff --git a/{self.path} b/{self.path}
--- a/{self.path}
+++ b/{self.path}
@@ -1,2 +1,0 @@
-removed
-removed
@@ -7 +5 @@
-old
+new
@@ -10,0 +9,2 @@
+added
+added
""", set(), set())

    def test_symbol_location_is_portable_and_one_based(self):
        symbol = {"location": {"uri": "file:///runner/base/Sources/Graphs/Some%20File.swift",
                               "position": {"line": 0}}}
        self.assertEqual(location(symbol), (self.path, 1))
        self.assertIsNone(location({}))

    def test_links_use_the_changed_side_and_source_fallback(self):
        prefix = self.url + "/pull/38/files#diff-" + hashlib.sha256(self.path.encode()).hexdigest()
        self.assertIn(prefix + "R10", self.links.link(self.path, 10, True))
        self.assertIn(prefix + "R5", self.links.link(self.path, 5, True))
        self.assertIn(prefix + "L1", self.links.link(self.path, 1, False))
        self.assertIn("/blob/base/Sources/Graphs/Some%20File.swift#L10", self.links.link(self.path, 10, False))
        self.assertIn("/blob/head/Sources/Graphs/Some%20File.swift#L8", self.links.link(self.path, 8, True))

    def test_changed_merge_coordinates_do_not_link_to_an_unrelated_line(self):
        self.links.drift[True].add(self.path)
        self.assertIn("/blob/merge/", self.links.link(self.path, 5, True))

    @patch("api_diff.diagnose", return_value=[])
    def test_compare_picks_the_correct_revision_and_ignores_moved_symbols(self, _diagnose):
        def snapshot(root, rows):
            root.mkdir()
            symbols = []
            for name, result, line in rows:
                symbols.append({
                    "identifier": {"precise": name},
                    "pathComponents": ["G", name],
                    "kind": {"identifier": "swift.method"},
                    "declarationFragments": [{"spelling": f"func {name}() -> {result}"}],
                    "location": {"uri": f"file:///{root.name}/Sources/Graphs/G.swift",
                                 "position": {"line": line - 1}},
                })
            (root / "baseline.json").write_text(json.dumps({"ABIRoot": {"children": []}}))
            (root / "conformances.json").write_text("{}")
            (root / "Graphs.symbols.json").write_text(json.dumps({"symbols": symbols, "relationships": []}))

        with tempfile.TemporaryDirectory() as tmp:
            base, pr = Path(tmp) / "base", Path(tmp) / "pr"
            snapshot(base, [("removed", "Int", 1), ("cost", "Int", 7), ("same", "Int", 8)])
            snapshot(pr, [("cost", "UInt", 5), ("same", "Int", 6), ("added", "Int", 9)])
            locations = {}
            edits, _, _ = api_diff.compare_snapshots(base, pr, locations)
            self.assertEqual(len(edits), 3)
            self.assertEqual({(old, new): locations[owner, old, new][1] for owner, old, new in edits}, {
                ("func removed() -> Int", ""): 1,
                ("func cost() -> Int", "func cost() -> UInt"): 5,
                ("", "func added() -> Int"): 9,
            })

    def test_links_outside_fences_and_counted_in_comment_budget(self):
        edits = [("Graph", "", f"func f{i}()") for i in range(1200)]
        links = {e: f"[source {n}](https://example.com/{n})" for n, e in enumerate(edits)}
        report = api_diff.render({"Default": (edits, [], {}), "All": (edits, [], {})}, links)
        self.assertIn("1200 added", report)
        self.assertIn("[source 0]", report)
        self.assertNotIn("[source", "".join(report.split("```")[1::2]))
        self.assertLess(len(report.encode()), 60000)
        self.assertIn("omitted", report)
        self.assertEqual(report.count("```") % 2, 0)

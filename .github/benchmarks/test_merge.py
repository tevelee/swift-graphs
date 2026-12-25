import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import merge
import report

from test_report import samples


def compared(base, head):
    base, head = samples(base), samples(head)
    result = report.compare(base, head, lambda side, cases: {n: (base if side == "base" else head)[n] for n in cases})
    report.check_pairs(result, lambda side, name: (base if side == "base" else head)[name])
    return result


class MergeTests(unittest.TestCase):
    def test_merged_shards_match_one_complete_run(self):
        base = {"A": 100, "B": 100, "C": 100, "D": 100, "same": 100, "removed": 5}
        head = {"A": 150, "B": 100, "C": 50, "D": 130, "same": 100, "new": 5}
        shards = []
        # The last shard has no slowdown to repeat.
        for names in ({"A", "C", "new"}, {"B", "D", "removed"}, {"same"}):
            shards.append(compared({n: v for n, v in base.items() if n in names},
                                   {n: v for n, v in head.items() if n in names}))
        whole = compared(base, head)
        for field in ("consistent", "regressions"):
            whole[field].sort()
        self.assertEqual(whole["regressions"], ["A", "D"])
        self.assertNotIn("repeat_base_ns", shards[-1])
        merged = merge.merge(shards)
        self.assertEqual(merged, whole)
        self.assertEqual(report.describe(merged), report.describe(whole))

    def test_rejects_shards_that_do_not_belong_together(self):
        first, second = compared({"A": 100}, {"A": 100}), compared({"B": 100}, {"B": 100})
        incomplete = {field: value for field, value in second.items() if field != "added"}
        for other in (first, {**second, "control": True}, {"head_ns": {"B": 100}}, incomplete):
            with self.subTest(other=other), self.assertRaises((KeyError, ValueError)):
                merge.merge([first, other])

    def test_requires_every_shard(self):
        with tempfile.TemporaryDirectory() as directory:
            for shard, name in enumerate("AB", 1):
                results = Path(directory) / f"shard-{shard}"
                results.mkdir()
                (results / "report.json").write_text(json.dumps(report.medians("head", samples({name: 100}))))
            with patch("sys.argv", ["merge.py", "--count", "2", directory]), patch("builtins.print"):
                merge.main()
            self.assertIn("Recorded 2 release benchmarks", (Path(directory) / "summary.md").read_text())
            with patch("sys.argv", ["merge.py", "--count", "3", directory]), self.assertRaises(ValueError):
                merge.main()


if __name__ == "__main__":
    unittest.main()

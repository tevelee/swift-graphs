import io
import unittest

from report import compare, medians, summary, validate_baseline


class BenchmarkReportTests(unittest.TestCase):
    def test_reads_raw_nanoseconds_and_quoted_names(self):
        csv = """#datatype tag,tag,tag,double,double
test,metric,unit,percentile,value
"Build/n=10,d=8",Time(wallclock),ns,50.0,1234
"Build/n=10,d=8",Time(wallclock),ns,90.0,2345
"Build/n=10,d=8",MallocCountTotal,,50.0,99
"""
        self.assertEqual(medians(io.StringIO(csv)), {"Build/n=10,d=8": 1234})

    def test_rejects_empty_partial_or_ambiguous_measurements(self):
        header = "test,metric,unit,percentile,value\n"
        row = "BFS,Time(wallclock),ns,50.0,100\n"
        for data in ("", row * 2, row.replace("100", "0"), row.replace("ns", "ms"),
                     row + "DFS,Time(wallclock),ns,90.0,120\n"):
            with self.subTest(data=data), self.assertRaises(ValueError):
                medians(io.StringIO(header + data))
        with self.assertRaises(ValueError):
            compare({"A": 1}, {"B": 1}, None)

    def test_repeats_only_strict_regressions_head_first(self):
        calls = []
        def repeat(side, cases):
            calls.append((side, cases))
            return {"A+": 100, "B": 100} if side == "base" else {"A+": 120, "B": 99}

        result = compare({"A+": 100, "B": 100, "boundary": 100, "removed": 1},
                         {"A+": 111, "B": 130, "boundary": 110, "new": 1}, repeat)
        self.assertEqual(calls, [("head", ["A+", "B"]), ("base", ["A+", "B"])])
        self.assertEqual(result["reproduced"], ["A+"])
        self.assertEqual(result["added"], ["new"])
        self.assertEqual(result["removed"], ["removed"])
        self.assertIn("1 of 2", summary(result))

    def test_empty_thresholds_are_not_a_clean_report(self):
        wall = {"metric": {"wallClock": {}}}
        data = {"results": [{"name": "BFS"}, [wall]]}
        validate_baseline(data, {"BFS": 100}, check_threshold=False)
        with self.assertRaises(ValueError):
            validate_baseline(data, {"BFS": 100}, check_threshold=True)
        wall["thresholds"] = {"relative": [2, 10]}
        validate_baseline(data, {"BFS": 100}, check_threshold=True)
        with self.assertRaises(ValueError):
            validate_baseline(data, {"DFS": 100}, check_threshold=True)

    def test_improvements_and_small_slowdowns_need_no_repeat(self):
        result = compare({"A": 100, "B": 100}, {"A": 50, "B": 109}, None)
        self.assertEqual(result["flagged"], [])
        self.assertIn("No slowdowns", summary(result))

    def test_incomplete_repeat_fails(self):
        with self.assertRaises(ValueError):
            compare({"A": 100}, {"A": 111}, lambda *_: {"wrong": 100})

    def test_large_report_keeps_all_results_and_summarizes_slowest_first(self):
        base = {str(i): 100 for i in range(120)}
        head = {name: 111 + int(name) for name in base}
        result = compare(base, head, lambda side, _: base if side == "base" else head)
        self.assertEqual(len(result["reproduced"]), 120)
        self.assertIn("`119`", summary(result))
        self.assertNotIn("`0`", summary(result))

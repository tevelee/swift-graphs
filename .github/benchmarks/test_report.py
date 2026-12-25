import argparse
import io
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import report

from report import Sample, compare, read_samples, summary, validate_baseline


def sample(value):
    return Sample(value, value, value, 10, 0)


def samples(values):
    return {name: sample(value) for name, value in values.items()}


class BenchmarkReportTests(unittest.TestCase):
    def test_every_pass_runs_and_exports_with_the_built_release_tool(self):
        for side in ("base", "head"):
            package = Path(side) / "Benchmarks"
            products = package / ".build/release"
            update, export = report.baseline_commands(package, "first", ["A+", "B(2)"])
            self.assertEqual(update[update.index("--benchmark-executable-paths") + 1],
                             str(products / "GraphsBenchmarks"))
            for command, operation in [(update, "update"), (export, "read")]:
                self.assertEqual(command[0], str(products / "BenchmarkTool"))
                self.assertEqual(command[command.index("--baseline-storage-path") + 1], str(package))
                self.assertEqual(command[command.index("--baseline-operation") + 1], operation)
                self.assertEqual(command[command.index("--baseline") + 1], "first")
                self.assertEqual(command[command.index("--filter") + 1], r"A\+|B\(2\)")
                self.assertEqual(command[command.index("--time-units") + 1], "nanoseconds")
                self.assertEqual([command[i + 1] for i, flag in enumerate(command) if flag == "--metrics"],
                                 list(report.METRICS))

    def test_builds_both_revisions_in_release_before_measuring(self):
        events = []
        def measure(root, output, side, cases, *, repeat):
            events.append(("measure", root))
            return samples({"A": 100})
        with tempfile.TemporaryDirectory() as output:
            argv = ["report.py", "--base", "old", "--head", "new", "--output", output]
            with (patch("sys.argv", argv), patch.object(report, "measure", measure), patch("builtins.print"),
                  patch.object(report, "build", lambda root: events.append(("build", root))),
                  patch.object(report, "same_inputs", return_value=False)):
                report.main()
        self.assertCountEqual(events[:2], [("build", Path("old")), ("build", Path("new"))])
        self.assertEqual(events[2:], [("measure", Path("old")), ("measure", Path("new"))])

    def test_failed_build_shows_its_output_and_stops(self):
        for status in (0, 1):
            completed = subprocess.CompletedProcess([], status, stdout="error: broken")
            with patch.object(subprocess, "run", return_value=completed) as run, patch("builtins.print") as output:
                if status:
                    with self.assertRaises(subprocess.CalledProcessError):
                        report.build(Path("head"))
                    output.assert_called_once_with("error: broken", flush=True)
                else:
                    report.build(Path("head"))
                    output.assert_not_called()
            command = run.call_args.args[0]
            self.assertIn("--disable-automatic-resolution", command)
            self.assertEqual(command[command.index("--benchmark-build-configuration") + 1], "release")

    def test_focused_run_requires_every_requested_case(self):
        with tempfile.TemporaryDirectory() as output:
            argv = ["report.py", "--head", ".", "--output", output, "--case", "A+", "--case", "B"]
            with (patch("sys.argv", argv), patch.object(report, "build"),
                  patch.object(report, "measure", return_value=samples({"B": 100})) as run):
                with self.assertRaisesRegex(ValueError, "missing head cases"):
                    report.main()
                run.assert_called_once_with(Path("."), Path(output), "head", ["A+", "B"], repeat=False)

    def test_shards_cover_every_case_once_on_both_sides(self):
        sides = {"base": {"A/1", "A/2", "B/1", "removed"}, "head": {"A/1", "A/2", "B/1", "new"}}
        shards = [report.shard_cases(sides, shard, 2) for shard in (1, 2)]
        for side, names in sides.items():
            measured = [name for cases in shards for name in cases[side]]
            self.assertEqual(sorted(measured), sorted(names))
        shared = sides["base"] & sides["head"]
        for cases in shards:
            self.assertEqual(shared & set(cases["base"]), shared & set(cases["head"]))
        # Without a filter the tool would run every benchmark.
        with self.assertRaisesRegex(ValueError, "no cases"):
            report.shard_cases({"base": {"A"}, "head": {"A", "B"}}, 2, 2)

    def test_shard_measures_only_its_cases(self):
        names = {"A", "B", "C"}
        with tempfile.TemporaryDirectory() as output:
            argv = ["report.py", "--base", "old", "--head", "new", "--output", output, "--shard", "2/2"]
            with (patch("sys.argv", argv), patch.object(report, "build"),
                  patch.object(report, "list_cases", return_value=names),
                  patch.object(report, "same_inputs", return_value=False),
                  patch.object(report, "measure", return_value=samples({"B": 100})) as run,
                  patch("builtins.print")):
                report.main()
            self.assertEqual([call.args[2:] for call in run.call_args_list], [("base", ["B"]), ("head", ["B"])])

    def test_single_shard_runs_without_a_filter(self):
        with tempfile.TemporaryDirectory() as output:
            argv = ["report.py", "--head", ".", "--output", output, "--shard", "1/1"]
            with (patch("sys.argv", argv), patch.object(report, "build"), patch.object(report, "list_cases") as listing,
                  patch.object(report, "measure", return_value=samples({"B": 100})) as run,
                  patch("builtins.print")):
                report.main()
            listing.assert_not_called()
            run.assert_called_once_with(Path("."), Path(output), "head", None, repeat=False)

    def test_reads_benchmark_listing(self):
        header = "Target 'GraphsBenchmarks' available benchmarks:"
        self.assertEqual(report.parse_cases(f"\n{header}\nBFS/n=10, d=8\nDFS\n\n"), {"BFS/n=10, d=8", "DFS"})
        for listing in ("", f"{header}\n", f"{header}\nBFS\nBFS\n", f"{header}\nBFS\n{header}\nDFS\n"):
            with self.subTest(listing=listing), self.assertRaises(ValueError):
                report.parse_cases(listing)

    def test_rejects_invalid_shards(self):
        self.assertEqual(report.shard_argument("4/4"), (4, 4))
        for value in ("0/4", "5/4", "4", "1/0", "a/b"):
            with self.subTest(value=value), self.assertRaises(argparse.ArgumentTypeError):
                report.shard_argument(value)

    def test_control_uses_prepared_build_inputs_including_local_edits(self):
        with tempfile.TemporaryDirectory() as root:
            base, head = Path(root) / "base", Path(root) / "head"
            inputs = ["Sources/Graphs/BFS.swift", "Benchmarks/GraphsBenchmarks/BFS.swift",
                      "Package.swift", "Package@swift-6.2.swift", "Benchmarks/Package.swift",
                      "Benchmarks/Package.resolved"]
            for directory in (base, head):
                for name in inputs:
                    path = directory / name
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_text('{"pins": []}')
            (head / "Benchmarks/README.md").write_text("New instructions")
            (base / "Benchmarks/Package.resolved").write_text('{"pins":[]}')
            self.assertTrue(report.same_inputs(base, head))
            for name in inputs:
                with self.subTest(name=name):
                    path = head / name
                    path.write_text('{"pins":[1]}')
                    self.assertFalse(report.same_inputs(base, head))
                    path.write_text('{"pins":[]}' if name.endswith("resolved") else '{"pins": []}')
            (head / "Sources/Graphs/New.swift").touch()
            self.assertFalse(report.same_inputs(base, head))

    def test_control_keeps_timing_evidence(self):
        base, head = samples({"A": 100}), samples({"A": 130})
        result = compare(base, head, lambda side, _: base if side == "base" else head, control=True)
        report.check_pairs(result, lambda side, _: sample(100))
        self.assertIn("Control", summary(result))
        self.assertEqual(result["separated"], ["A"])
        self.assertIn("+30.0%", summary(result))

    def test_repeat_and_pairs_keep_resource_costs_in_base_head_order(self):
        base, head = samples({"A": 100}), samples({"A": 120})
        repeat = {"base": Sample(99, 100, 101, 10, 5, 96, 512),
                  "head": Sample(119, 120, 121, 10, 2, 95, 256)}
        result = compare(base, head, lambda side, _: {"A": repeat[side]})
        self.assertEqual(result["repeat_base_cpu_ns"], {"A": 96})
        self.assertEqual(result["repeat_head_peak_bytes"], {"A": 256})
        self.assertEqual(result["repeat_head_allocations"], {"A": 2})

        calls = []

        def measure(side, name):
            i = len(calls)
            calls.append(side)
            if side == "base":
                return Sample(99, 100, 101, 10, 0, 90 + i, 1024)
            return Sample(119, 120, 121, 10, None, 70 + i, None)

        report.check_pairs(result, measure)
        self.assertEqual(result["pairs_cpu_ns"]["A"][:2], [[90, 71], [93, 72]])
        self.assertEqual(result["pairs_peak_bytes"]["A"], [[1024, None]] * 8)
        self.assertEqual(result["pairs_allocations"]["A"], [[0, None]] * 8)
        self.assertEqual(result["pairs_ns"]["A"], [[100, 120]] * 8)
        self.assertEqual(result["regressions"], ["A"])

    def test_paired_runs_distinguish_order_bias_and_persistent_cost(self):
        names = ["order", "stable", "occasional", "threshold", "oneOutlier"]
        base, head = samples(dict.fromkeys(names, 100)), samples(dict.fromkeys(names, 150))
        result = compare(base, head, lambda side, _: base if side == "base" else head)
        calls = {n: [] for n in names}

        def measure(side, name):
            i = len(calls[name])
            calls[name].append(side)
            if name == "order":
                return sample(100 if i % 2 == 0 else 150)
            if side == "base":
                return sample(100)
            return sample({"stable": 120, "occasional": 140 if i < 12 else 100,
                           "threshold": 110, "oneOutlier": 100 if i < 2 else 120}[name])

        report.check_pairs(result, measure)
        for name in names:
            self.assertEqual(calls[name], ["base", "head", "head", "base"] * 4)
        self.assertEqual(set(result["consistent"]), {"stable", "oneOutlier"})
        self.assertEqual(result["consistent"], result["regressions"])
        self.assertEqual(result["pairs_ns"]["order"][:2], [[100, 150], [150, 100]])
        self.assertIn("8/8", summary(result))
        self.assertIn("7/8", summary(result))
        self.assertIn("4/8", summary(result))

    def test_control_classifies_even_a_consistent_gap_as_variability(self):
        base, head = samples({"A": 100}), samples({"A": 150})
        result = compare(base, head, lambda side, _: base if side == "base" else head, control=True)
        report.check_pairs(result, lambda side, _: sample(100 if side == "base" else 150))
        self.assertEqual(result["consistent"], ["A"])
        self.assertEqual(result["regressions"], [])
        self.assertIn("8/8", summary(result))
        self.assertIn("Control", summary(result))
        self.assertNotIn("Repeated slowdowns", summary(result))

    def test_unmeasured_cases_are_explicit(self):
        base, head = samples({"A": 100}), samples({"A": 150})
        result = compare(base, head, lambda side, _: base if side == "base" else head)
        report.check_pairs(result, lambda *_: self.fail("unexpected call"), budget=0)
        self.assertEqual(result["pairs_ns"], {})
        self.assertEqual(result["pairs_allocations"], {})
        self.assertEqual(result["regressions"], [])
        self.assertIn("1 unverified", summary(result))

    def test_reads_raw_nanoseconds_and_quoted_names(self):
        csv = """#datatype tag,tag,tag,double,double,long
test,metric,unit,percentile,value,iterations
"Build/n=10,d=8",Time(wallclock),ns,25.0,1100,12
"Build/n=10,d=8",Time(wallclock),ns,50.0,1234,12
"Build/n=10,d=8",Time(wallclock),ns,75.0,2345,12
"Build/n=10,d=8",Malloc(total),K,50.0,9900,12
"Build/n=10,d=8",Time(totalCPU),ns,50.0,1111,12
"Build/n=10,d=8",Memory(residentpeak),M,50.0,24772608,12
"""
        name = "Build/n=10,d=8"
        rows = read_samples(io.StringIO(csv))
        self.assertEqual(rows, {name: Sample(1100, 1234, 2345, 12, 9900, 1111, 24772608)})
        result = compare(rows, rows, None)
        self.assertEqual(result["head_peak_bytes"][name], 24772608)
        self.assertEqual(result["base_cpu_ns"][name], 1111)
        self.assertEqual(result["base_allocations"][name], 9900)

        def export(command, **kwargs):
            directory = Path(command[command.index("--path") + 1])
            (directory / "Current_run.influx.csv").write_text(csv)

        with patch.object(report.subprocess, "run", export):
            self.assertEqual(report.measure_one(Path("."), name), rows[name])

    def test_missing_malloc_metrics_are_reported_as_unavailable(self):
        csv = "test,metric,unit,percentile,value,iterations\n" + "".join(
            f"BFS,Time(wallclock),ns,{p},100,10\n" for p in (25, 50, 75))
        head = read_samples(io.StringIO(csv))
        result = compare(samples({"BFS": 100}), head, None)
        self.assertIsNone(result["head_peak_bytes"]["BFS"])
        self.assertIsNone(result["head_cpu_ns"]["BFS"])
        self.assertIn("0 unchanged, 1 unavailable", summary(result))

    def test_rejects_empty_partial_or_ambiguous_measurements(self):
        header = "test,metric,unit,percentile,value,iterations\n"
        row = "BFS,Time(wallclock),ns,50.0,100,10\n"
        valid = row + row.replace("50.0", "25.0") + row.replace("50.0", "75.0") + "BFS,Malloc(total),,50.0,0,10\n"
        for data in ("", valid + row, valid.replace("100", "0"), valid.replace("ns", "ms"),
                     valid.replace("75.0", "90.0"), valid.replace("25.0,100", "25.0,101"),
                     valid + "BFS,Time(totalCPU),ms,50.0,100,10\n",
                     valid + "BFS,Memory(residentpeak),M,50.0,-1,10\n",
                     valid + "DFS,Time(wallclock),ns,90.0,120,10\n"):
            with self.subTest(data=data), self.assertRaises(ValueError):
                read_samples(io.StringIO(header + data))
        with self.assertRaises(ValueError):
            compare(samples({"A": 1}), samples({"B": 1}), None)

    def test_noisy_repeated_dijkstra_from_pr_73_stays_visible(self):
        name = "Snapshots/Dijkstra/stream-1000"
        base = {name: Sample(835583, 859135, 893951, 15, 494)}
        head = {name: Sample(943103, 1099775, 1425407, 15, 494)}
        again = {"base": Sample(808447, 814591, 831487, 15, 494),
                 "head": Sample(1032703, 1098751, 1222655, 15, 494)}
        result = compare(base, head, lambda side, _: {name: again[side]})
        self.assertEqual(result["reproduced"], [name])
        self.assertEqual(result["separated"], [])
        report.check_pairs(result, lambda side, _: sample(100))
        self.assertIn(name, summary(result))
        self.assertIn("0 of 1", summary(result))

    def test_requires_separation_in_both_passes_and_enough_observations(self):
        base = samples({"clear": 100, "boundary": 100, "short": 100})
        head = samples({name: 120 for name in base})
        again = dict(head, boundary=Sample(110, 120, 130, 10, 0), short=Sample(120, 120, 120, 2, 0))
        result = compare(base, head, lambda side, _: base if side == "base" else again)
        self.assertEqual(result["separated"], ["clear"])
        self.assertEqual(len(result["reproduced"]), 3)

    def test_direction_and_allocation_summary_uses_shared_cases_only(self):
        base = samples({"faster": 100, "same": 100, "removed": 5})
        head = {"faster": Sample(80, 80, 80, 20, 2), **samples({"same": 90, "new": 100})}
        result = compare(base, head, None)
        self.assertEqual(result["faster"], ["faster"])
        self.assertEqual(result["allocation_changes"], {"faster": [0, 2]})
        body = summary(result)
        for text in ("1 faster", "-15.0%", "15.0%", "1 increased"):
            self.assertIn(text, body)

    def test_repeats_only_strict_regressions_head_first(self):
        calls = []
        def repeat(side, cases):
            calls.append((side, cases))
            return samples({"A+": 100, "B": 100} if side == "base" else {"A+": 120, "B": 99})

        result = compare(samples({"A+": 100, "B": 100, "boundary": 100, "removed": 1}),
                         samples({"A+": 111, "B": 130, "boundary": 110, "new": 1}), repeat)
        self.assertEqual(calls, [("head", ["A+", "B"]), ("base", ["A+", "B"])])
        self.assertEqual(result["reproduced"], ["A+"])
        self.assertEqual(result["added"], ["new"])
        self.assertEqual(result["removed"], ["removed"])
        report.check_pairs(result, lambda side, _: sample(100))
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
        result = compare(samples({"A": 100, "B": 100}), samples({"A": 50, "B": 109}), None)
        self.assertEqual(result["flagged"], [])
        self.assertIn("No slowdowns", summary(result))

    def test_incomplete_repeat_fails(self):
        with self.assertRaises(ValueError):
            compare(samples({"A": 100}), samples({"A": 111}), lambda *_: samples({"wrong": 100}))

    def test_large_report_keeps_all_results_and_summarizes_slowest_first(self):
        base = {str(i): 100 for i in range(120)}
        head = {name: 111 + int(name) for name in base}
        base, head = samples(base), samples(head)
        result = compare(base, head, lambda side, _: base if side == "base" else head)
        self.assertEqual(len(result["reproduced"]), 120)
        report.check_pairs(result, lambda side, _: sample(100))
        self.assertIn("`119`", summary(result))
        self.assertNotIn("`0`", summary(result))

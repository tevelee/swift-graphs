import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "Benchmarks/Compilation"))
import measure


class CompilationTests(unittest.TestCase):
    def test_extracts_client_cost_and_preserves_unavailable_counters(self):
        stats = {"time.swift.perform-sema.wall": 0.012, "Sema.NumConstraintScopes": 42}
        sil = "// specialized route\nsil shared @first\n// route\n// specialized Array.init\n"
        result = measure.compiler_metrics(stats, sil)
        self.assertEqual(result["semantic_seconds"], 0.012)
        self.assertEqual(result["constraint_scopes"], 42)
        self.assertEqual(result["specialized_functions"], 2)
        self.assertIsNone(measure.compiler_metrics({}, "")["constraint_scopes"])

    def test_instruction_counters_distinguish_the_total_from_compiler_phases(self):
        stats = {"time.swift-frontend.Client-all-arm64_apple_macosx13.0-sil-O.instr": 100,
                 "time.swift.perform-sema.instr": 12, "time.swift.SIL optimization.instr": 65,
                 "time.swift-driver.Client.instr": 20}
        result = measure.compiler_metrics(stats, "")
        self.assertEqual(result["frontend_instructions"], 100)
        self.assertEqual(result["semantic_instructions"], 12)
        self.assertEqual(result["sil_optimization_instructions"], 65)
        stats["time.swift-frontend.other.instr"] = 50
        self.assertIsNone(measure.frontend_instructions(stats))
        self.assertIsNone(measure.frontend_instructions({"time.swift-frontend.Client.instr": 0}))

    def test_build_reports_separate_edits_modules_and_incomplete_totals(self):
        stations = iter(["Paris", "Vienna", "Prague", "Budapest"])
        paths = []

        def run(command, **kwargs):
            if command[:2] == ["swift", "build"]:
                self.assertIn("-stats-output-dir", command)
                stats = Path(command[-1])
                paths.append(stats)
                jobs = [("Client", len(paths))]
                if len(paths) == 1:
                    jobs += [("Graphs", 4), ("Graphs", 5), ("HeapModule", 6), ("HeapModule", None)]
                if len(paths) == 3:
                    jobs += [("Graphs", 7)]
                for i, (module, count) in enumerate(jobs):
                    report = stats / f"stats-{i}-swift-frontend-{module}-main.swift-arm64-o-Onone-{count}.json"
                    data = {f"time.swift-frontend.{module}-main.swift-arm64-o-Onone.instr": count}
                    report.write_text(json.dumps(data if count else {}))
            stdout = "" if command[0] == "swift" else next(stations)
            return subprocess.CompletedProcess(command, 0, stdout)

        with tempfile.TemporaryDirectory() as root:
            directory = Path(root)
            (directory / "Sources/Client").mkdir(parents=True)
            with patch.object(measure.subprocess, "run", run), patch.object(measure, "probe", return_value={}):
                result = measure.measure(directory, "debug", measure.fixture(False), build_stats=True)
            self.assertEqual(len(set(paths)), 1)
            with self.assertRaisesRegex(RuntimeError, "Client"):
                measure.consume_build_stats(paths[0], clean=False)
            (paths[0] / "stats-0-swift-frontend-Client-main.swift.json").write_text("{}")
            with self.assertRaisesRegex(RuntimeError, "Graphs"):
                measure.consume_build_stats(paths[0], clean=True)
        clean, first, second, third = result["build_frontends"]
        self.assertEqual(clean["Graphs"], {"jobs": 2, "instructions": 9})
        self.assertEqual(clean["HeapModule"], {"jobs": 2, "instructions": None})
        self.assertEqual(first, {"Client": {"jobs": 1, "instructions": 2}})
        self.assertEqual(second["Graphs"], {"jobs": 1, "instructions": 7})
        self.assertEqual(third, {"Client": {"jobs": 1, "instructions": 4}})
        self.assertEqual(result["graphs_rebuilt_on_edits"], [2])

    def test_fixture_edits_change_only_the_station_name(self):
        for generic in (False, True):
            for ranking in (False, True):
                source = measure.fixture(generic)
                if ranking:
                    source = measure.with_ranking(source)
                self.assertEqual(source.count("Paris"), 1)
                self.assertEqual("func route<" in source, generic)
                self.assertEqual(".pageRank(" in source, ranking)
                self.assertEqual(".eigenvector(" in source, ranking)

    def test_release_comparisons_select_bfs_for_each_hop_count(self):
        # The workflow compiles the head fixture against both libraries. 0.14.0
        # requires an explicit strategy, even for an unweighted route.
        for core, generic in [(True, False), (False, False), (False, True)]:
            with self.subTest(core=core, generic=generic):
                source = measure.fixture(generic, core=core)
                calls = [line for line in source.splitlines() if "trains.shortestDistance(" in line]
                self.assertEqual(len(calls), 2 if core else 1)
                for call in calls:
                    self.assertIn("using: .bfs()", call)

    def test_query_fixture_calls_all_three_graph_operations(self):
        for generic in (False, True):
            source = measure.fixture(generic, queries=True)
            self.assertEqual(source.count("Paris"), 1)
            for spelling in ("graph.shortestPath(fromAnyOf:", "graph.eccentricities(", "graph.maximumFlow("):
                self.assertIn(spelling, source)
                self.assertNotIn(spelling, measure.fixture(generic))

    def test_queries_require_full_before_building(self):
        for flags in ([], ["--core"], ["--pathfinding-only"]):
            result = subprocess.run([sys.executable, measure.__file__, "--queries", *flags],
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 2)
            self.assertIn("--queries requires --full", result.stderr)

    def test_ranking_requires_analysis_before_building(self):
        for flags in ([], ["--pathfinding-only"]):
            result = subprocess.run([sys.executable, measure.__file__, "--ranking", *flags],
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 2)
            self.assertIn("--ranking requires --full", result.stderr)

    def test_only_builds_get_stable_hashing_and_recompilations_stay_visible(self):
        stations = iter(["Paris", "Vienna", "Prague", "Budapest"])
        builds = []

        def run(command, **kwargs):
            if command[:2] == ["swift", "build"]:
                env = kwargs["env"]
                self.assertEqual(env["SWIFT_DETERMINISTIC_HASHING"], "1")
                self.assertEqual(env["DEVELOPER_DIR"], "toolchain")
                builds.append(command)
                stdout = "Compiling Graphs Search.swift" if len(builds) == 2 else ""
            else:
                self.assertNotIn("env", kwargs)
                stdout = "" if command[0] == "swift" else next(stations)
            return subprocess.CompletedProcess(command, 0, stdout)

        with tempfile.TemporaryDirectory() as root:
            directory = Path(root)
            (directory / "Sources/Client").mkdir(parents=True)
            with patch.dict(os.environ, {"DEVELOPER_DIR": "toolchain"}, clear=True):
                with patch.object(measure.subprocess, "run", run), patch.object(measure, "probe", return_value={}):
                    with patch.object(measure, "executable_sizes", return_value={"stripped": 42}):
                        result = measure.measure(directory, "release", measure.fixture(True))
                        self.assertEqual(result["executable_bytes"]["stripped"], 42)
                self.assertNotIn("SWIFT_DETERMINISTIC_HASHING", os.environ)
        self.assertEqual(len(builds), 4)
        self.assertNotIn("build_frontends", result)
        self.assertNotIn("-stats-output-dir", builds[0])
        self.assertEqual(result["graphs_rebuilt_on_edits"], [1])

    def test_a_successful_build_cannot_reuse_the_previous_executable(self):
        def run(command, **kwargs):
            # Each build succeeds but the executable still reports the clean build's station.
            stdout = "" if command[0] == "swift" else "Paris\n"
            return subprocess.CompletedProcess(command, 0, stdout)

        with tempfile.TemporaryDirectory() as root:
            directory = Path(root)
            (directory / "Sources/Client").mkdir(parents=True)
            with patch.object(measure.subprocess, "run", run), patch.object(measure, "probe", return_value={}):
                with self.assertRaisesRegex(RuntimeError, "Vienna.*Paris"):
                    measure.measure(directory, "debug", measure.fixture(False))

    def test_code_sizes_exclude_other_sections_and_missing_data_is_explicit(self):
        self.assertEqual(measure.text_bytes("Section __text: 1234\nSection __const: 100\n"), 1234)
        self.assertEqual(measure.text_bytes(".text 4567 4096\n.text.more 99 0\n"), 4567)
        with self.assertRaisesRegex(ValueError, "text section"):
            measure.text_bytes("unknown format")

    def test_sizes_strip_a_copy_and_keep_the_original_executable(self):
        with tempfile.TemporaryDirectory() as root:
            binary = Path(root) / "Client"
            binary.write_bytes(b"0123456789")

            def strip(command):
                copy = Path(command[-1])
                self.assertEqual(copy.read_bytes(), binary.read_bytes())
                copy.write_bytes(b"012345")

            with patch.object(measure.subprocess, "check_call", strip), \
                 patch.object(measure.subprocess, "check_output", return_value="Section __text: 4"):
                sizes = measure.executable_sizes(binary)
            self.assertEqual(binary.read_bytes(), b"0123456789")
            self.assertEqual(sizes, {"linked": 10, "stripped": 6, "text": 4})

    def test_import_only_fixture_cannot_accidentally_call_graph_algorithms(self):
        self.assertEqual(measure.fixture(False, import_only=True).splitlines(), ['import Graphs', 'print("Paris")'])
        for flag in ["--generic", "--queries", "--views", "--memoized-views", "--products", "--ranking"]:
            result = subprocess.run([sys.executable, measure.__file__, "--import-only", flag], capture_output=True, text=True)
            self.assertEqual(result.returncode, 2)
            self.assertIn("--import-only cannot", result.stderr)

    def test_memoized_views_need_an_isolated_release_fixture(self):
        for flags in [["--memoized-views"], ["--memoized-views", "--views", "-c", "release"]]:
            result = subprocess.run([sys.executable, measure.__file__, *flags], capture_output=True, text=True)
            self.assertEqual(result.returncode, 2)

    def test_view_timings_preserve_each_sample_and_reject_incomplete_runs(self):
        rows = "Budapest\n" + "first 17\nlast 99\n" * 9
        with patch.object(measure.subprocess, "check_output", return_value=rows) as run:
            self.assertEqual(measure.view_timings("Client", "Budapest"), {"first": [17] * 9, "last": [99] * 9})
            self.assertEqual(run.call_args.kwargs["env"]["SWIFT_DETERMINISTIC_HASHING"], "1")
            with self.assertRaisesRegex(RuntimeError, "Paris"):
                measure.view_timings("Client", "Paris")
            run.return_value = rows + "first 1\n"
            with self.assertRaisesRegex(RuntimeError, "Incomplete"):
                measure.view_timings("Client", "Budapest")

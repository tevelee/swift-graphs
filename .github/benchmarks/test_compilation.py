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

    def test_fixture_edits_change_only_the_station_name(self):
        for generic in (False, True):
            source = measure.fixture(generic)
            self.assertEqual(source.count("Paris"), 1)
            self.assertEqual("func route<" in source, generic)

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
                    result = measure.measure(directory, "release", measure.fixture(True))
                self.assertNotIn("SWIFT_DETERMINISTIC_HASHING", os.environ)
        self.assertEqual(len(builds), 4)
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

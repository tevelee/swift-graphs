from pathlib import Path
import sys
import unittest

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
            self.assertEqual(source.count("Paris"), 2)
            self.assertEqual("func route<" in source, generic)

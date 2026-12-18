import io
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from release import COMPATIBILITY, check, completed_clients, main, reviews_for


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.edit = ("Search", "func path()", "")
        self.replacement = ("Strategy", "", "func path()")
        self.warning = "func Search.path() has been removed"
        self.group = dict(client="paths", reason="Shared factory", migration="Keep the call",
                          traits=["full"], edits=[self.edit, self.replacement], warnings=[self.warning])

    def problems(self, edits, warnings, trait="full"):
        return check(trait, edits, warnings, [self.group], {"paths"})

    @patch("release.api_diff.compare")
    def test_core_only_removal_fails_the_published_comparison(self, compare):
        removed = ("Graph", "func neighbors()", "")
        compare.return_value = {
            "Default": ([], [], {}),
            "All": ([], [], {}),
            "Core": ([removed], [], {}),
        }
        with TemporaryDirectory() as directory:
            root = Path(directory)
            report = root / "report.json"
            for trait in ("default", "full", "core"):
                for side in ("release", "candidate"):
                    (root / f"{trait}-{side}.log").write_text(f"{trait.title()} client passed\n")
            args = ["release.py", "0.0.0", directory, "--client-results", directory, "--report", str(report)]
            with patch.object(sys, "argv", args), patch("sys.stdout", io.StringIO()), patch("sys.stderr", io.StringIO()):
                self.assertEqual(main(), 1)
            self.assertEqual(compare.call_args.kwargs["configurations"]["core"][1], ["--disable-default-traits"])
            results = json.loads(report.read_text())["traits"]
            self.assertEqual(set(results), {"core", "default", "full"})
            self.assertIn("neighbors()", results["core"]["problems"][0])

    def test_review_must_name_real_configurations(self):
        for traits in ([], ["full", "defaultt"], "default"):
            with self.subTest(traits=traits), self.assertRaisesRegex(ValueError, "traits"):
                check("default", [], [], [dict(self.group, traits=traits)], {"paths"})

    def test_move_requires_exact_replacement_and_trait(self):
        edits = [self.edit, self.replacement]
        self.assertFalse(self.problems(edits, [self.warning]))
        self.assertTrue(self.problems(edits, [self.warning], "default"))
        self.assertTrue(self.problems([self.edit], [self.warning]))
        self.assertTrue(self.problems([self.edit, ("Strategy", "", "func path(cost: Int)")], [self.warning]))
        self.assertTrue(self.problems(edits, [self.warning, self.warning]))

    def test_unchanged_or_additive_surface_needs_no_review(self):
        self.assertFalse(self.problems([], []))
        self.assertFalse(self.problems([self.replacement], []))

    def test_unreported_symbol_change_and_digester_only_change_both_fail(self):
        self.assertTrue(self.problems([("Graph", "func v()", "func v() throws")], []))
        self.assertTrue(self.problems([], ["changed generic signature"]))

    def test_reviews_need_justification_migration_and_client(self):
        for key in ("reason", "migration", "client"):
            with self.subTest(key=key), self.assertRaises(ValueError):
                check("full", [], [], [dict(self.group, **{key: ""})], {"paths"})
        with self.assertRaises(ValueError):
            check("full", [], [], [self.group], set())

    def test_011_factory_moves_can_land_independently(self):
        reviews = reviews_for(COMPATIBILITY, "0.11.0")
        clients = {group["client"] for group in reviews}

        def moved(text):
            return "iterativelyDeepeningDFS" in text or "func dag<" in text or ".dag(" in text

        for trait in ("core", "default", "full"):
            groups = [review for review in reviews if trait in review["traits"]]
            for include in (True, False):
                edits = [edit for review in groups for edit in review["edits"] if moved(" ".join(edit)) == include]
                warnings = [w for review in groups for w in review["warnings"] if moved(w) == include]
                with self.subTest(trait=trait, include=include):
                    self.assertTrue(edits and warnings)
                    self.assertFalse(check(trait, edits, warnings, reviews, clients))
                    self.assertTrue(check(trait, edits, warnings[1:], reviews, clients))

    def test_full_only_client_is_not_required_in_default_build(self):
        self.assertFalse(check("default", [], [], [self.group], set()))

    def test_client_must_have_finished_in_both_runs_of_the_requested_trait(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            for trait in ("core", "default", "full"):
                for side in ("release", "candidate"):
                    (root / f"{trait}-{side}.log").write_text(
                        f"Verified searchFactories()\nVerified {side}Only()\n"
                        + ("Verified tourFactories()\n" if trait == "full" else "")
                        + f"{trait.title()} client passed\n"
                    )
            self.assertEqual(completed_clients(root, "core"), {"searchFactories"})
            self.assertEqual(completed_clients(root, "full"), {"searchFactories", "tourFactories"})
            default = completed_clients(root, "default")
            self.assertEqual(default, {"searchFactories"})
            review = dict(self.group, client="tourFactories", traits=["default"])
            with self.assertRaisesRegex(ValueError, "tourFactories"):
                check("default", [self.edit, self.replacement], [self.warning], [review], default)

    def test_client_results_must_be_complete_and_match_the_build(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "default-release.log").write_text("Verified paths()\nDefault client passed\n")
            for marker in ("", "Full client passed\n"):
                (root / "default-candidate.log").write_text("Verified paths()\n" + marker)
                with self.subTest(marker=marker), self.assertRaisesRegex(ValueError, "default-candidate"):
                    completed_clients(root, "default")

    def test_new_release_gets_no_old_exceptions(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "0.11.0.json").write_text('[{"client": "paths"}]')
            self.assertEqual(len(reviews_for(root, "0.11.0")), 1)
            self.assertEqual(reviews_for(root, "0.12.0"), [])
            with self.assertRaises(ValueError):
                reviews_for(root, "../0.11.0")

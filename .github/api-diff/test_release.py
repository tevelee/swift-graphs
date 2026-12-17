import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from release import check, reviews_for


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.edit = ("Search", "func path()", "")
        self.replacement = ("Strategy", "", "func path()")
        self.warning = "func Search.path() has been removed"
        self.group = dict(client="paths", reason="Shared factory", migration="Keep the call",
                          traits=["full"], edits=[self.edit, self.replacement], warnings=[self.warning])

    def problems(self, edits, warnings, trait="full"):
        return check(trait, edits, warnings, [self.group], {"paths"})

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

    def test_new_release_gets_no_old_exceptions(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "0.11.0.json").write_text('[{"client": "paths"}]')
            self.assertEqual(len(reviews_for(root, "0.11.0")), 1)
            self.assertEqual(reviews_for(root, "0.12.0"), [])
            with self.assertRaises(ValueError):
                reviews_for(root, "../0.11.0")

import unittest

from releases import select_pair


class ReleasePairTests(unittest.TestCase):
    def test_selects_two_highest_stable_versions(self):
        tags = ["0.9.0", "v0.11.0", "0.12.0-beta.1", "0.10.0", "misc"]
        self.assertEqual(select_pair(tags), ("0.10.0", "v0.11.0"))

    def test_tag_push_can_precede_or_follow_publication(self):
        for tags in (["0.11.0"], ["0.11.0", "0.12.0", "0.13.0"]):
            self.assertEqual(select_pair(tags, "0.12.0"), ("0.11.0", "0.12.0"))

    def test_rejects_duplicate_versions_missing_predecessor_and_invalid_tags(self):
        for tags, candidate in [(["0.10.0"], None), (["0.9.0", "v0.9.0", "0.10.0"], None),
                                (["0.9.0"], "main"), (["0.11.0"], "0.10.0")]:
            with self.subTest(tags=tags, candidate=candidate), self.assertRaises(ValueError):
                select_pair(tags, candidate)

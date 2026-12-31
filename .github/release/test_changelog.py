import unittest

from changelog import NOTES_LIMIT, late_entries, name_version, names_version, notes, parse, require, required_versions

CHANGELOG = """# Changelog

What changed.

## Unreleased

Find a route faster.

### Added

- A search
  with two lines.

## [0.12.0](https://github.com/tevelee/swift-graphs/releases/tag/0.12.0) - 2026-12-19 — Trees

### Fixed

- A crash.

## 0.11.0
"""


class ParseTests(unittest.TestCase):
    def test_reads_linked_and_plain_versions(self):
        unreleased, trees, oldest = parse(CHANGELOG)
        self.assertEqual((unreleased.version, unreleased.entries), (None, 1))
        self.assertEqual((trees.version, trees.name, trees.entries), ("0.12.0", "0.12.0 — Trees", 1))
        self.assertEqual((oldest.version, oldest.name, oldest.body), ("0.11.0", "0.11.0", ""))

    def test_ignores_headings_in_code(self):
        code = "```bash\n## Build\nswift build\n```\n\n### Added"
        self.assertIn("## Build", parse(CHANGELOG.replace("### Added", code))[0].body)

    def test_rejects_repeated_entries_from_a_merge(self):
        for marker in ["-", "*"]:
            with self.subTest(marker=marker):
                text = CHANGELOG.replace("### Added", f"### Changed\n\n{marker} A search\n  with two lines.\n\n### Added")
                with self.assertRaisesRegex(ValueError, "Duplicate entry.*Unreleased.*A search"):
                    name_version(text, "1.0.0", "", "2026-12-29")
                with self.assertRaisesRegex(ValueError, "Duplicate entry.*1.0.0.*A search"):
                    notes(text.replace("## Unreleased", "## 1.0.0"), "")

    def test_merge_can_repeat_a_category_with_different_entries(self):
        for heading in ["Added", "Changed", "Fixed", "Performance"]:
            with self.subTest(heading=heading):
                merged = f"### {heading}\n\n- A view.\n\n### {heading}   "
                text = CHANGELOG.replace("### Added", merged)
                with self.assertRaisesRegex(ValueError, f"Duplicate category.*Unreleased.*{heading}"):
                    name_version(text, "1.0.0", "", "2026-12-30")
                with self.assertRaisesRegex(ValueError, f"Duplicate category.*1.0.0.*{heading}"):
                    notes(text.replace("## Unreleased", "## 1.0.0"), "")

    def test_categories_are_scoped_to_the_version_and_ignore_examples(self):
        example = "### Fixed\n\n```markdown\n### Fixed\n```\n\n#### Fixed\n\n### Example\n\n### Example"
        text = CHANGELOG.replace("### Added", example)
        named = name_version(text, "1.0.0", "", "2026-12-30")
        self.assertIn(example, notes(named, ""))

    def test_checks_whole_entries_within_one_version(self):
        text = CHANGELOG.replace("### Added", "### Added\n\n- A search\n  with a different example.\n- A crash.")
        named = name_version(text, "1.0.0", "", "2026-12-29")
        self.assertEqual(parse(named)[1].entries, 3)
        self.assertIn("with a different example.", notes(named, ""))

    def test_ignores_example_bullets_when_counting_or_checking_entries(self):
        example = "```markdown\n- A search\n  with two lines.\n- A search\n  with two lines.\n```"
        text = CHANGELOG.replace("### Added", example + "\n\n### Added")
        named = name_version(text, "1.0.0", "", "2026-12-29")
        self.assertEqual(parse(named)[1].entries, 1)
        self.assertIn(example, notes(named, ""))

    def test_rejects_unreadable_headings(self):
        for old, new in [
            ("## Unreleased", "## Next"), ("## 0.11.0", "## v0.11.0"), ("## 0.11.0", "## 0.11"),
            ("## 0.11.0", "## 0.11.0 Trees"), ("## 0.11.0", "## Unreleased"), ("## 0.11.0", "## 0.12.0"),
            ("## 0.11.0", "## 0.13.0"), ("## 0.11.0", "## 0.10.0"), ("## Unreleased", "## 0.31.0"),
        ]:
            with self.subTest(new=new), self.assertRaises(ValueError):
                parse(CHANGELOG.replace(old, new))


class NameTests(unittest.TestCase):
    def test_moves_entries_under_the_version(self):
        text = name_version(CHANGELOG, "0.13.0", "Faster routes", "2026-12-25")
        self.assertIn(
            "## Unreleased\n\n"
            "## [0.13.0](https://github.com/tevelee/swift-graphs/releases/tag/0.13.0) - 2026-12-25 — Faster routes\n\n"
            "Find a route faster.\n",
            text,
        )
        unreleased, released, *earlier = parse(text)
        self.assertEqual(unreleased.body, "")
        self.assertEqual((released.name, released.body), ("0.13.0 — Faster routes", parse(CHANGELOG)[0].body))
        self.assertEqual(earlier, parse(CHANGELOG)[1:])

    def test_the_headline_is_optional(self):
        self.assertEqual(parse(name_version(CHANGELOG, "0.12.1", " ", "2026-12-25"))[1].name, "0.12.1")

    def test_accepts_only_the_next_version(self):
        for version in ["0.12.1", "0.13.0", "1.0.0"]:
            with self.subTest(version=version):
                self.assertEqual(parse(name_version(CHANGELOG, version, "", "2026-12-25"))[1].version, version)
        for version in ["0.11.1", "0.12.2", "0.13.1", "0.31.0", "2.0.0", "v0.13.0", "0.13", ""]:
            with self.subTest(version=version), self.assertRaises(ValueError):
                name_version(CHANGELOG, version, "", "2026-12-25")

    def test_a_rerun_keeps_the_named_version(self):
        text = name_version(CHANGELOG, "0.13.0", "", "2026-12-25")
        self.assertEqual(name_version(text, "0.13.0", "", "2026-12-26"), text)

    def test_a_manual_retry_reproduces_the_tagged_tree_even_after_midnight(self):
        tagged = name_version(CHANGELOG, "0.13.0", "Routes", "2026-12-25")
        retry = name_version(CHANGELOG, "0.13.0", "Routes", "2026-12-26", tagged=tagged)
        self.assertEqual(retry, tagged)
        changed = CHANGELOG.replace("A search", "A different search")
        self.assertNotEqual(name_version(changed, "0.13.0", "Routes", "2026-12-26", tagged=tagged), tagged)
        self.assertNotEqual(name_version(CHANGELOG, "0.13.0", "New title", "2026-12-26", tagged=tagged), tagged)

    def test_links_lead_to_the_files_of_the_version(self):
        guide = "https://github.com/tevelee/swift-graphs/blob/{}/README.md"
        text = CHANGELOG.replace("Find a route faster.", guide.format("main")).replace("- A crash.", f"- {guide.format('main')}")
        named = parse(name_version(text, "0.13.0", "", "2026-12-25"))
        self.assertIn(guide.format("0.13.0"), named[1].body)
        self.assertIn(guide.format("main"), named[2].body)

    def test_requires_entries(self):
        with self.assertRaises(ValueError):
            name_version(CHANGELOG.replace("- A search", "A search"), "0.13.0", "", "2026-12-25")


    def test_a_commit_names_a_version_by_renaming_the_unreleased_section(self):
        for heading in ["## 0.13.0", "## 0.13.0 — Faster routes", "## Unreleased\n\n## 0.13.0"]:
            with self.subTest(heading=heading):
                text = CHANGELOG.replace("## Unreleased", heading)
                unreleased, released = parse(text)[:2]
                self.assertEqual((unreleased.body, released.version), ("", "0.13.0"))
                self.assertEqual(released.body, parse(CHANGELOG)[0].body)
                self.assertTrue(names_version(text, CHANGELOG))

    def test_other_commits_name_no_version(self):
        named = CHANGELOG.replace("## Unreleased", "## 0.13.0")
        new_entry = named.replace("## 0.13.0", "## Unreleased\n\n- Another search.\n\n## 0.13.0")
        self.assertFalse(names_version(new_entry, named))
        self.assertFalse(names_version(CHANGELOG.replace("- A crash.", "- A crash in a search."), CHANGELOG))
        self.assertFalse(names_version(CHANGELOG + "\n## 0.10.0\n", CHANGELOG))
        self.assertFalse(names_version(CHANGELOG, None))


class GuideTests(unittest.TestCase):
    def test_every_requirement_gets_the_version(self):
        guide = """
        .package(url: "https://github.com/tevelee/swift-graphs.git", .upToNextMinor(from: "0.12.0"))
        .package(url: "https://github.com/tevelee/swift-graphs.git", .upToNextMinor(from: "0.12.0"), traits: ["Full"])
        macOS 10.15.0 or later
        """
        self.assertEqual(required_versions(guide), ["0.12.0", "0.12.0"])
        self.assertEqual(require(guide, "0.13.0"), guide.replace("0.12.0", "0.13.0"))
        self.assertEqual(required_versions("No requirement"), [])


class NotesTests(unittest.TestCase):
    def test_lists_entries_then_pull_requests(self):
        text = notes(name_version(CHANGELOG, "0.13.0", "", "2026-12-25"), "* Add a search by @tevelee\n")
        self.assertTrue(text.startswith("Find a route faster.\n\n### Added\n"))
        self.assertIn("https://github.com/tevelee/swift-graphs/compare/0.12.0...0.13.0", text)
        self.assertIn("<summary>Pull requests</summary>\n\n* Add a search by @tevelee\n\n</details>", text)

    def test_a_version_named_in_a_commit_links_to_the_same_guides_as_a_requested_release(self):
        guide = "https://github.com/tevelee/swift-graphs/blob/main/Sources/Graphs/Graphs.docc/Migration.md#search"
        entry = f"Read the [guide]({guide}) or the [previous guide]({guide.replace('/main/', '/0.12.0/')})."
        text = CHANGELOG.replace("Find a route faster.", entry)
        committed = text.replace("## Unreleased", "## 0.13.0")
        requested = name_version(text, "0.13.0", "", "2026-12-25")
        pull_requests = f"* Update the [guide]({guide})"
        result = notes(committed, pull_requests)
        self.assertEqual(result, notes(requested, pull_requests))
        self.assertTrue(result.startswith(entry.replace("/main/", "/0.13.0/")))
        self.assertIn(pull_requests, result)

    def test_drops_a_pull_request_list_that_does_not_fit(self):
        text = notes(name_version(CHANGELOG, "0.13.0", "", "2026-12-25"), "* PR\n" * NOTES_LIMIT)
        self.assertLessEqual(len(text), NOTES_LIMIT)
        self.assertIn("- A search", text)
        self.assertNotIn("<details>", text)

    def test_requires_entries(self):
        with self.assertRaises(ValueError):
            notes("## Unreleased\n\n## 0.13.0\n\n## 0.12.0\n", "")


class LateEntryTests(unittest.TestCase):
    def test_finds_entries_added_after_the_release(self):
        released = {"0.12.0": CHANGELOG}
        self.assertEqual(late_entries(CHANGELOG, released.get), [])
        late = CHANGELOG.replace("- A crash.", "- A crash.\n- A late entry.")
        self.assertEqual(late_entries(late, released.get), ["0.12.0"])

    def test_accepts_corrections_and_versions_from_before_the_changelog(self):
        corrected = CHANGELOG.replace("- A crash.", "- A crash in a search.")
        self.assertEqual(late_entries(corrected, {"0.12.0": CHANGELOG}.get), [])
        self.assertEqual(late_entries(CHANGELOG, {}.get), [])


if __name__ == "__main__":
    unittest.main()

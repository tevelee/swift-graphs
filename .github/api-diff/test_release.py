import io
import json
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import release
from client_fixture import client_log
from release import COMPATIBILITY, check, compare, completed_clients, main, renames_for, reviews_for, trait_changes


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.edit = ("Search", "func path()", "")
        self.replacement = ("Strategy", "", "func path()")
        self.warning = "func Search.path() has been removed"
        self.group = dict(client="paths", reason="Shared factory", migration="Keep the call",
                          traits=["full"], edits=[self.edit, self.replacement], warnings=[self.warning])

    def problems(self, edits, warnings, trait="full"):
        return check(trait, edits, warnings, [self.group], {"paths"})

    def test_removed_diagram_method_is_not_hidden_by_the_same_graph_method(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            base, pr = root / "base", root / "pr"
            for package in (base, pr):
                (package / "Sources/Graphs").mkdir(parents=True)
                (package / "Sources/GraphsSwiftUI").mkdir()
                (package / "Package.swift").write_text("""
                    // swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", targets: [
                        .target(name: "Graphs"),
                        .target(name: "GraphsSwiftUI", dependencies: ["Graphs"])
                    ])
                """.lstrip())
                original = "public struct Node { public func draw() {} }"
                (package / "Sources/Graphs/Node.swift").write_text(original)
                (package / "Sources/GraphsSwiftUI/Node.swift").write_text(
                    original if package == base else "public struct Node {}")

            # The fixture does not need Apple frameworks, so exercise the macOS path on Linux too.
            with patch("release.sys") as host, patch.object(Path, "cwd", return_value=pr), \
                    patch("release.CONFIGURATIONS", {"default": ("Default", [])}):
                host.platform = "darwin"
                edits, warnings, _ = compare(base, root / "cache", "fixture")["Default"]
            self.assertIn(("GraphsSwiftUI.Node", "func draw()", ""), edits)
            self.assertTrue(any("GraphsSwiftUI" in warning and "draw" in warning for warning in warnings))
            self.assertTrue(check("default", edits, warnings, [], set()))

    def test_transitive_trait_changes_follow_the_features_a_client_keeps(self):
        def package(**traits):
            return {"traits": [{"name": name, "enabledTraits": enabled} for name, enabled in traits.items()]}

        before = package(default=["Full"], Full=["Routing", "Pathfinding"], Routing=["Pathfinding"], Pathfinding=[])
        indirect = package(default=["Full"], Full=["Routing"], Routing=["Pathfinding"], Pathfinding=[], New=[])
        self.assertEqual(trait_changes(before, indirect), [])
        reduced = package(Full=["Routing"], Routing=[], Pathfinding=[])
        self.assertEqual(trait_changes(before, reduced), [
            "SwiftPM trait Full no longer enables Pathfinding",
            "SwiftPM trait Routing no longer enables Pathfinding",
            "SwiftPM trait default no longer enables Full",
            "SwiftPM trait default no longer enables Pathfinding",
            "SwiftPM trait default no longer enables Routing",
        ])

    def test_explicit_trait_breaks_survive_clean_declaration_comparisons(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            base, pr = root / "base", root / "pr"
            for package, family, routing in [(base, "Advanced", '"Pathfinding"'), (pr, "Tours", "")]:
                (package / "Sources/Graphs").mkdir(parents=True)
                (package / "Sources/Graphs/Graph.swift").write_text("""
                    public struct Graph {}
                    #if Pathfinding
                    extension Graph { public func path() {} }
                    #endif
                """)
                (package / "Package.swift").write_text(f"""
                    // swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", traits: [
                        .default(enabledTraits: ["Pathfinding"]),
                        .trait(name: "Pathfinding"),
                        .trait(name: "Routing", enabledTraits: [{routing}]),
                        .trait(name: "{family}"),
                        .trait(name: "Full", enabledTraits: ["Pathfinding", "Routing", "{family}"])
                    ], targets: [.target(name: "Graphs")])
                """.lstrip())
            with patch.object(Path, "cwd", return_value=pr):
                results = compare(base, root / "cache", "fixture")
            for name in ("Default", "Core", "All"):
                self.assertEqual(results[name][0], [])
            self.assertEqual(results["Default"][1], [])
            self.assertEqual(results["Core"][1], [])
            warnings = results["All"][1]
            self.assertEqual(warnings, [
                "SwiftPM trait Advanced was removed",
                "SwiftPM trait Routing no longer enables Pathfinding",
            ])
            self.assertEqual(len(check("full", [], warnings, [], set())), 2)
            review = dict(self.group, edits=[], warnings=warnings[:1])
            self.assertEqual(check("full", [], warnings, [review], {"paths"}),
                             ["Unreviewed diagnostic: SwiftPM trait Routing no longer enables Pathfinding"])

    def test_deployment_targets_can_break_a_client_without_changing_any_declarations(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            base, pr = root / "base", root / "pr"
            for package, targets in [(base, '.macOS(.v13), .iOS(.v15), .watchOS("9.0"), .tvOS(.v14)'),
                                     (pr, '.macOS(.v14), .iOS(.v14), .watchOS("9.0.0"), .visionOS(.v1)')]:
                (package / "Sources/Graphs").mkdir(parents=True)
                (package / "Sources/Graphs/Node.swift").write_text("public struct Node {}")
                (package / "Package.swift").write_text(f"""
                    // swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", platforms: [{targets}],
                                          targets: [.target(name: "Graphs")])
                """.lstrip())
            with patch.object(Path, "cwd", return_value=pr), \
                    patch("release.CONFIGURATIONS", {"default": ("Default", [])}):
                edits, warnings, _ = compare(base, root / "cache", "fixture")["Default"]
            self.assertEqual(edits, [])
            self.assertEqual(warnings, [
                "Minimum deployment target for macos changed from 13.0 to 14.0",
                "Minimum deployment target for tvos changed from 14.0 to implicit",
                "Minimum deployment target for visionos changed from implicit to 1.0",
            ])
            self.assertTrue(check("default", edits, warnings, [], set()))
            review = dict(self.group, traits=["default"], edits=[], warnings=warnings)
            self.assertFalse(check("default", edits, warnings, [review], {"paths"}))

    def compare_manifests(self, results, published, candidate):
        with patch("release.manifest", side_effect=[published, candidate]), \
                patch("release.snapshots.valid", return_value=True), patch("release.api_diff.snapshot"), \
                patch("release.api_diff.compare_snapshots", return_value=([], [], {})):
            return compare(results / "base", results / "cache", "fixture", client_manifests=results)

    def test_removed_library_products_include_the_manifest_selected_by_each_compiler(self):
        def package(*libraries):
            products = [{"name": name, "type": {"library": ["automatic"]}} for name in libraries]
            return {"platforms": [], "products": products, "traits": []}

        with TemporaryDirectory() as directory:
            results = Path(directory)
            base = package("Graphs", "GraphsSwiftUI")
            candidate = package("Graphs", "NewLibrary")
            candidate["products"].append({"name": "GraphsSwiftUI", "type": {"executable": None}})
            (results / "6.2-release.json").write_text(json.dumps(base))
            (results / "6.2-candidate.json").write_text(json.dumps(candidate))
            report = self.compare_manifests(results, base, base)
            warning = "SwiftPM library product GraphsSwiftUI was removed"
            self.assertEqual(report["All"][1], [f"Swift 6.2: {warning}"])
            self.assertEqual(report["Default"][1], [])
            self.assertEqual(report["Core"][1], [])
            report = self.compare_manifests(results, base, candidate)
            self.assertEqual(report["All"][1], [warning])

    def test_full_report_catches_a_minimum_raised_only_for_an_older_compiler(self):
        def macos(version):
            return {"platforms": [{"platformName": "macos", "version": version}], "products": [], "traits": []}

        with TemporaryDirectory() as directory:
            results = Path(directory)
            for compiler, minimum in [("5.9", "14.0"), ("6.0", "12.0"), ("6.3", "13.0")]:
                (results / f"{compiler}-release.json").write_text(json.dumps(macos("13.0")))
                (results / f"{compiler}-candidate.json").write_text(json.dumps(macos(minimum)))
            report = self.compare_manifests(results, macos("13.0"), macos("13.0"))
            warning = "Swift 5.9: Minimum deployment target for macos changed from 13.0 to 14.0"
            self.assertEqual(report["All"][1], [warning])
            self.assertEqual(report["Default"][1], [])
            self.assertEqual(report["Core"][1], [])
            self.assertTrue(check("full", [], [warning], [], set()))
            review = dict(self.group, traits=["full"], edits=[], warnings=[warning])
            self.assertEqual(check("full", [], [warning], [review], {"paths"}), [])

    def test_client_manifests_require_both_packages_and_skip_already_reported_changes(self):
        with TemporaryDirectory() as directory:
            results = Path(directory)
            with self.assertRaises(ValueError):
                release.client_manifest_changes(results, [])
            (results / "6.2-release.json").write_text('{"platforms": [], "products": []}')
            with self.assertRaises(FileNotFoundError):
                release.client_manifest_changes(results, [])
            (results / "6.2-candidate.json").write_text(
                '{"platforms": [{"platformName": "ios", "version": "16.0"}], "products": []}')
            reported = ["Minimum deployment target for ios changed from implicit to 16.0"]
            self.assertEqual(release.client_manifest_changes(results, reported), [])
            (results / "6.2-release.json").unlink()
            with self.assertRaises(FileNotFoundError):
                release.client_manifest_changes(results, [])

    @patch("release.compare")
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
                    (root / f"{trait}-{side}.log").write_text(client_log(trait) + "\n")
            args = ["release.py", "0.0.0", directory, "--client-results", directory, "--report", str(report)]
            with patch.object(sys, "argv", args), patch("sys.stdout", io.StringIO()), patch("sys.stderr", io.StringIO()):
                self.assertEqual(main(), 1)
            results = json.loads(report.read_text())["traits"]
            self.assertEqual(set(results), {"core", "default", "full"})
            self.assertIn("neighbors()", results["core"]["problems"][0])

    @patch("release.manifest", return_value={"platforms": [], "products": [], "traits": []})
    @patch("release.api_diff.compare_snapshots", return_value=([], [], {}))
    def test_only_the_requested_release_snapshots_are_rebuilt(self, _, manifest):
        built = []

        def snapshot(package, directory, flags, module):
            built.append((package.name, module, tuple(flags)))
            directory.mkdir()
            for name in ("baseline.json", f"{module}.symbols.json"):
                (directory / name).write_text("{}")

        with TemporaryDirectory() as directory, patch("release.api_diff.snapshot", side_effect=snapshot), \
                patch("release.sys") as host:
            published, baselines = Path(directory) / "published", Path(directory) / "saved/baselines"
            candidate = Path.cwd().name
            flags = [(), ("--disable-default-traits",), ("--enable-all-traits",)]

            def verify(key, modules, rebuild):
                built.clear()
                self.assertEqual(set(compare(published, baselines, key)), {"Core", "Default", "All"})
                expected = [(candidate, module, config) for module in modules for config in flags]
                expected.extend(("published", module, config) for module in rebuild for config in flags)
                self.assertCountEqual(built, expected)

            host.platform = "darwin"
            verify("one", ["Graphs"], ["Graphs"])  # Before the first diagram release.
            (published / "Sources/GraphsSwiftUI").mkdir(parents=True)
            both = ["Graphs", "GraphsSwiftUI"]
            verify("one", both, ["GraphsSwiftUI"])
            verify("one", both, [])
            verify("two", both, both)
            host.platform = "linux"
            verify("three", ["Graphs"], ["Graphs"])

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

    def test_published_reviews_apply_independently(self):
        for register in sorted(COMPATIBILITY.glob("*.json")):
            reviews = reviews_for(COMPATIBILITY, register.stem)
            clients = {entry["client"] for entry in reviews}
            for group in reviews:
                client = group["client"]
                for trait in group["traits"]:
                    with self.subTest(tag=register.stem, trait=trait, client=client):
                        edits, warnings = group["edits"], group["warnings"]
                        self.assertFalse(check(trait, edits, warnings, reviews, clients))
                        # Without its only change, a group no longer applies.
                        if len(warnings) > 1 or warnings and any(old for _, old, _ in edits):
                            self.assertTrue(check(trait, edits, warnings[1:], reviews, clients))
                        if len(edits) > 1 and any(old for _, old, _ in edits[:-1]):
                            self.assertTrue(check(trait, edits[:-1], warnings, reviews, clients))

    def test_renames_require_nonempty_type_names(self):
        for name in ("", ".Result", "Search.", "Search..Result", "   ", None):
            for old, new in ((name, "BFS"), ("Search", name)):
                with self.subTest(old=old, new=new), self.assertRaisesRegex(ValueError, "Invalid type rename"):
                    renames_for([dict(self.group, renames={old: new})])

    @patch("release.run_clients")
    def test_invalid_renames_fail_before_building_clients(self, run_clients):
        review = dict(self.group, renames={".Result": "Visit"})
        with TemporaryDirectory() as directory:
            args = ["release.py", "0.0.0", directory, "--report", str(Path(directory) / "report.json")]
            with patch.object(sys, "argv", args), patch("release.reviews_for", return_value=[review]):
                with self.assertRaisesRegex(ValueError, "Invalid type rename"):
                    main()
        run_clients.assert_not_called()

    def test_a_type_has_one_destination_per_configuration(self):
        first = dict(self.group, traits=["default", "full"], renames={"Search": "BFS"})
        second = dict(self.group, traits=["core"], renames={"Search": "Visits"})
        self.assertEqual(renames_for([first, second])["core"], {"Search": "Visits"})
        self.assertEqual(renames_for([first, first]), renames_for([first]))
        second["traits"].append("full")
        with self.assertRaisesRegex(ValueError, "full.*Search.*BFS.*Visits"):
            renames_for([first, second])

    def test_renames_apply_to_the_configurations_of_their_group(self):
        reviews = [dict(self.group, renames={"Search": "BFS"}), dict(self.group, traits=["core", "full"], renames={"Tour": "Path"})]
        self.assertEqual(renames_for(reviews), {"default": {}, "full": {"Search": "BFS", "Tour": "Path"}, "core": {"Tour": "Path"}})

    def test_full_only_client_is_not_required_in_default_build(self):
        self.assertFalse(check("default", [], [], [self.group], set()))

    def test_client_must_have_finished_in_both_runs_of_the_requested_trait(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            for trait in ("core", "default", "full"):
                for side in ("release", "candidate"):
                    (root / f"{trait}-{side}.log").write_text(client_log(trait) + "\n")
            self.assertIn("searchFactories", completed_clients(root, "core"))
            self.assertIn("tourFactories", completed_clients(root, "full"))
            default = completed_clients(root, "default")
            self.assertNotIn("tourFactories", default)
            review = dict(self.group, client="tourFactories", traits=["default"])
            with self.assertRaisesRegex(ValueError, "tourFactories"):
                check("default", [self.edit, self.replacement], [self.warning], [review], default)

    def test_new_checks_can_finish_in_different_orders(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            good = client_log("core")
            extra = "Verified extraCheck()\n"
            (root / "core-release.log").write_text(extra + good + "\n")
            candidate = good.replace("Core client passed", extra + "Core client passed")
            (root / "core-candidate.log").write_text(candidate + "\n")
            self.assertIn("extraCheck", completed_clients(root, "core"))

    def test_reused_logs_require_complete_matching_checks(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            good = client_log("full") + "\n"
            for bad in ("Full client passed\n", client_log("default") + "\n",
                        good.replace("Verified tourFactories()\n", ""),
                        good.replace("Verified observedFlows()", r"Verified \(#function)"),
                        "Verified extraCheck()\n" + good, "Verified customGraph()\n" + good,
                        good.replace("Full client passed", "")):
                with self.subTest(bad=bad):
                    (root / "full-release.log").write_text(good)
                    (root / "full-candidate.log").write_text(bad)
                    with self.assertRaisesRegex(ValueError, "full-(release|candidate)"):
                        completed_clients(root, "full")

    def test_new_release_gets_no_old_exceptions(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "0.11.0.json").write_text('[{"client": "paths"}]')
            self.assertEqual(len(reviews_for(root, "0.11.0")), 1)
            self.assertEqual(reviews_for(root, "0.12.0"), [])
            with self.assertRaises(ValueError):
                reviews_for(root, "../0.11.0")

import io
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from api_diff import TRAITS, changes, compare, constrained, diagnose, follows, main, modules, rename, renamed, render
from release import CONFIGURATIONS, check


class APIDiffTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("swift-api-digester") or sys.platform == "darwin", "requires a Swift toolchain")
    def test_real_modules(self):
        # A non-default trait must be enabled on BOTH sides of the comparison.
        with tempfile.TemporaryDirectory() as root:
            base, pr = Path(root) / "base", Path(root) / "pr"
            for package in (base, pr):
                sources = package / "Sources/Graphs"
                sources.mkdir(parents=True)
                (package / "Package.swift").write_text("""
                    // swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs",
                                          traits: [.default(enabledTraits: ["Pathfinding"]),
                                                   .trait(name: "Pathfinding"), .trait(name: "GridGraph")],
                                          targets: [.target(name: "Graphs")])
                """.lstrip())
                (sources / "Graphs.swift").write_text("""
                    public struct Grid<T: Equatable> {
                        public func cost() -> Int { 1 }
                        @discardableResult public func visit() -> Bool { true }
                        #if !Pathfinding
                        public func coreOnly() {}
                        #endif
                        #if GridGraph
                        public var distance: Int { 0 }
                        #endif
                    }
                    public protocol Graph {}
                    public protocol IncidenceGraph: Graph {}
                    public protocol AlgorithmObserving {}
                    public protocol SearchAlgorithm: AlgorithmObserving {}
                    extension Graph { public func search() -> Int { 1 } }
                    public protocol Marker { func mark() }
                    private func helper() {}
                """)
            with (base / "Sources/Graphs/Graphs.swift").open("a") as source:
                source.write("""
                    #if GridGraph
                    extension Graph {
                        public func search(depth: Int) {}
                        public func distanceMetrics(from: Int) {}
                        public func diameter() {}
                        public var radius: Int { 1 }
                        public var order: Int { 0 }
                    }
                    #endif
                """)
            source = pr / "Sources/Graphs/Graphs.swift"
            export = "#if compiler(>=6.3)\n@export(implementation)\n#endif\n"
            source.write_text(source.read_text().replace("-> Int", "-> Double")
                              .replace("public func cost", export + "public func cost")
                              .replace("@discardableResult public", export + "@discardableResult public")
                              .replace("public func coreOnly", "private func coreOnly")
                              .replace("public var distance", "private var distance")
                              .replace("private func helper", "private func changed") + """
                #if GridGraph
                extension Marker { public func mark() {} }
                extension Graph { public var order: Double { 0 } }
                extension Grid: Marker where T: Hashable {}
                extension Grid {
                    public func path() {}
                }
                extension IncidenceGraph {
                    public var distanceMetrics: Int { 0 }
                    public static var example: Int { 0 }
                    @available(*, deprecated) public var legacy: Int { 0 }
                    public func search(limit: Int) {}
                    public func schedule() {}
                    public func schedule(limit: Int) {}
                }
                extension SearchAlgorithm { public static func dfs() {} }
                extension Int { public func adjacent() {} }
                #endif
            """)
            results = compare(base, pr, configurations=CONFIGURATIONS)
            for package in (base, pr):
                self.assertEqual(list((package / ".build").rglob("v5/units")), [], "built an index store")
            for trait, (name, _) in CONFIGURATIONS.items():
                edits, warnings, _ = results[name]
                problems = check(trait, edits, warnings, [], set())
                self.assertTrue(any("func cost()" in issue for issue in problems))
                self.assertFalse(any("func visit()" in issue for issue in problems), problems)
                self.assertEqual(any("var distance" in issue for issue in problems), trait == "full")
                self.assertEqual(any("coreOnly()" in issue for issue in problems), trait == "core")
            report = render({name: results[name] for name, _ in TRAITS.values()})
            self.assertEqual(results["All"][2]["New graph properties"], ["distanceMetrics"])
            self.assertEqual(results["All"][2]["Graph names no longer exposed"], ["diameter", "radius"])
            self.assertFalse(any(results["Default"][2].values()))
            self.assertIn("11 added", report)
            self.assertIn("**New graph methods** · 1 — `schedule`", report)
            self.assertIn("**New graph properties** · 1 — `distanceMetrics`", report)
            self.assertIn("**Graph names no longer exposed** · 2 — `diameter`, `radius`", report)
            self.assertIn("**Overloads on existing names** · 1 — `search`", report)
            self.assertIn("**Strategy factories** · 1 — `dfs`", report)
            self.assertIn("**Extensions on foreign types** · 1 — `Int`", report)
            self.assertIn("3 modified", report)
            self.assertIn("5 removed", report)
            self.assertIn("- func cost() -> Int", report)
            self.assertIn("+ func cost() -> Double", report)
            self.assertIn("+ func path()\n", report)
            self.assertIn("+ func adjacent()", report)
            self.assertIn("+ func mark() // default implementation", report)
            self.assertIn("+ extension Grid : Marker where T : Hashable", report)
            self.assertIn("Grid.distance has been removed", report)
            self.assertIn("return type change", report)
            self.assertNotIn("helper", report)
            self.assertNotIn("changed()", report)
            self.assertEqual(report.count("+ func cost()"), 1)

    @unittest.skipUnless(shutil.which("swift-api-digester") or sys.platform == "darwin", "requires a Swift toolchain")
    def test_external_conformances_break_unchanged_generic_calls(self):
        with tempfile.TemporaryDirectory() as root:
            base, pr = Path(root) / "base", Path(root) / "pr"
            client = Path(root) / "Client.swift"
            client.write_text("""
                import Graphs
                struct Label: VertexProperty {}
                func property<P: VertexProperty>(_ type: P.Type) {}
                func weight<W: NonnegativeWeight>(_ type: W.Type) {}
                property(Label?.self)
                weight(UInt64.self)
                @available(macOS 13, *)
                func unsigned() { weight(UInt.self) }
            """)
            for package in (base, pr):
                sources = package / "Sources/Graphs"
                sources.mkdir(parents=True)
                (package / "Package.swift").write_text("""// swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", targets: [.target(name: "Graphs")])
                """)
                (sources / "Graphs.swift").write_text(f"""
                    public protocol NonnegativeWeight {{}}
                    @available(macOS {"13" if package == base else "99"}, *)
                    extension UInt: NonnegativeWeight {{}}
                    {"extension UInt64: NonnegativeWeight {}" if package == base else ""}
                    public protocol VertexProperty {{}}
                    extension Optional: VertexProperty
                        where Wrapped: VertexProperty{", Wrapped: Hashable" if package == pr else ""} {{}}
                """)

            edits, warnings, _ = compare(base, pr, configurations={"default": TRAITS["default"]})["Default"]
            for package in (base, pr):
                result = subprocess.run(["swiftc", "-typecheck", "-I", modules(package), client],
                                        capture_output=True, text=True)
                if package == base:
                    self.assertEqual(result.returncode, 0, result.stderr)
                else:
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("UInt64", result.stderr)
                    self.assertIn("Hashable", result.stderr)
                    if sys.platform == "darwin":
                        self.assertIn("macOS 99", result.stderr)
            optional = "extension Swift.Optional : VertexProperty where Wrapped : "
            self.assertCountEqual(edits, [
                ("Swift.UInt64", "extension Swift.UInt64 : NonnegativeWeight", ""),
                ("Swift.Optional", optional + "VertexProperty", optional + "Hashable, Wrapped : VertexProperty"),
            ])
            self.assertIn("Swift.UInt: extension Swift.UInt : NonnegativeWeight now requires macOS 99.0", warnings)
            self.assertEqual(len(check("default", edits, [], [], set())), 2)

    @unittest.skipUnless(shutil.which("swift-api-digester") or sys.platform == "darwin", "requires a Swift toolchain")
    def test_local_conformances_from_a_nonisolated_client(self):
        with tempfile.TemporaryDirectory() as root:
            base, pr = Path(root) / "base", Path(root) / "pr"
            for package in (base, pr):
                sources = package / "Sources/Graphs"
                sources.mkdir(parents=True)
                (package / "Package.swift").write_text("""// swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", platforms: [.macOS(.v13)], targets: [.target(name: "Graphs")])
                """)
                (sources / "Graphs.swift").write_text(f"""
                    public struct Entry: {"@MainActor" if package == pr else ""} Equatable {{}}
                    public struct WasIsolated: {"@MainActor" if package == base else ""} Equatable {{}}
                    public struct StillIsolated: @MainActor Equatable {{}}
                    public protocol Profile {{}}
                    public struct Table<T> {{}}
                    {"@available(macOS 14, *)" if package == pr else ""}
                    extension Table: Profile where T: Equatable {{}}
                    @available(macOS 14, *) public struct Diagram {{}}
                    @available(macOS {"15" if package == pr else "14"}, *)
                    extension Diagram: Profile {{}}
                    @available(macOS 15, *) public protocol Style {{}}
                    @available(macOS {"16" if package == pr else "15"}, *)
                    extension Diagram: Style {{}}
                    public struct Path {{}}
                    {"@available(macOS, unavailable)" if package == pr else ""}
                    extension Path: Equatable {{}}
                """)

            edits, warnings, _ = compare(base, pr, configurations={"default": TRAITS["default"]})["Default"]
            expected = ["extension Entry : Swift.Equatable"]
            if sys.platform == "darwin":
                expected += ["extension Table : Profile where T : Equatable", "extension Path : Swift.Equatable"]
                expected += ["extension Diagram : Profile", "extension Diagram : Style"]
            self.assertCountEqual([w for w in warnings if "nonisolated" in w],
                                  [f"{d} no longer type-checks in a nonisolated client" for d in expected])
            self.assertTrue(check("default", edits, warnings, [], set()))

    @unittest.skipUnless(shutil.which("swift-api-digester") or sys.platform == "darwin", "requires a Swift toolchain")
    def test_overload_preference_changes_a_saved_factory(self):
        with tempfile.TemporaryDirectory() as root:
            base, pr = Path(root) / "base", Path(root) / "pr"
            client = Path(root) / "Client.swift"
            client.write_text("import Graphs\nlet make = Search.dijkstra\n_ = make(1)\n")
            for package in (base, pr):
                sources = package / "Sources/Graphs"
                sources.mkdir(parents=True)
                (package / "Package.swift").write_text("""// swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", targets: [.target(name: "Graphs")])
                """)
                (sources / "Graphs.swift").write_text(f"""
                    public enum Search {{
                        {"@_disfavoredOverload" if package == pr else ""}
                        public static func dijkstra(weight: Int) -> Int {{ weight }}
                        {"@_disfavoredOverload" if package == base else ""}
                        public static func dijkstra() -> Int {{ 1 }}
                    }}
                """)

            edits, warnings, additions = compare(base, pr, configurations={"default": TRAITS["default"]})["Default"]
            for package in (base, pr):
                result = subprocess.run(["swiftc", "-typecheck", "-I", modules(package), client],
                                        capture_output=True, text=True)
                if package == base:
                    self.assertEqual(result.returncode, 0, result.stderr)
                else:
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("argument", result.stderr)
            explicit = "static func dijkstra(weight: Int) -> Int"
            stored = "static func dijkstra() -> Int"
            self.assertCountEqual(edits, [
                ("Search", explicit, "@_disfavoredOverload " + explicit),
                ("Search", "@_disfavoredOverload " + stored, stored),
            ])
            self.assertTrue(check("default", edits, warnings, [], set()))
            self.assertFalse(any(additions.values()))

    @unittest.skipUnless(shutil.which("swift-api-digester") or sys.platform == "darwin", "requires a Swift toolchain")
    def test_platform_restrictions_break_an_unchanged_call(self):
        with tempfile.TemporaryDirectory() as root:
            base, pr = Path(root) / "base", Path(root) / "pr"
            for package in (base, pr):
                sources = package / "Sources/Graphs"
                sources.mkdir(parents=True)
                (package / "Package.swift").write_text("""// swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", targets: [.target(name: "Graphs")])
                """)
                (sources / "Graphs.swift").write_text(f"""
                    public enum Routes {{
                        @available(macOS {"13" if package == base else "99"}, iOS 16, *)
                        public static func search() {{}}
                        @available(iOS {"16" if package == base else "15"}, *)
                        public static func search(from: Int) {{}}
                        {"@available(watchOS, unavailable)" if package == pr else ""}
                        public static func walk() {{}}
                        @available(tvOS, introduced: 14, obsoleted: {"18.2" if package == base else "18.1"})
                        public static func plan() {{}}
                        {"@available(iOS, deprecated)" if package == pr else ""}
                        public static func legacy() {{}}
                        @available(macOS 13, *)
                        {"@available(*, noasync)" if package == pr else ""}
                        public static func wait() {{}}
                        {"@available(*, noasync)" if package == base else ""}
                        public static func wait(from: Int) {{}}
                        @available(*, noasync)
                        public static func unchanged() {{}}
                    }}
                """)

            edits, warnings, _ = compare(base, pr, configurations={"default": TRAITS["default"]})["Default"]
            asynchronous = Path(root) / "Async.swift"
            asynchronous.write_text("import Graphs\n@available(macOS 13, *) func use() async { Routes.wait() }\n")
            for package in (base, pr):
                result = subprocess.run(["swiftc", "-swift-version", "6", "-typecheck", "-I", modules(package), asynchronous],
                                        capture_output=True, text=True)
                self.assertEqual(result.returncode == 0, package == base, result.stderr)
                if package == pr:
                    self.assertIn("unavailable from asynchronous contexts", result.stderr)
            if sys.platform == "darwin":
                client = Path(root) / "Client.swift"
                client.write_text("import Graphs\n@available(macOS 13, *) func use() { Routes.search() }\n")
                for package in (base, pr):
                    result = subprocess.run(["swiftc", "-typecheck", "-I", modules(package), client],
                                            capture_output=True, text=True)
                    self.assertEqual(result.returncode == 0, package == base, result.stderr)
                    if package == pr:
                        self.assertIn("macOS 99", result.stderr)
            problems = check("default", edits, warnings, [], set())
            self.assertTrue(any("search()" in p and "macOS 99" in p for p in problems), problems)
            self.assertTrue(any("walk()" in p and "watchOS" in p for p in problems), problems)
            self.assertTrue(any("plan()" in p and "tvOS 18.1" in p for p in problems), problems)
            self.assertTrue(any("wait()" in p and "availability" in p for p in problems), problems)
            self.assertFalse(any("wait(from:" in p or "unchanged()" in p for p in problems), problems)
            self.assertFalse(any("search(from:" in p or "legacy()" in p or "iOS 16" in p for p in problems), problems)

    @unittest.skipUnless(shutil.which("swift-api-digester") or sys.platform == "darwin", "requires a Swift toolchain")
    def test_conditional_default_leaves_an_existing_conformer_without_a_witness(self):
        with tempfile.TemporaryDirectory() as root:
            base, pr = Path(root) / "base", Path(root) / "pr"
            client = Path(root) / "Client.swift"
            client.write_text("""
                import Graphs
                struct Sparse: VertexListGraph {
                    var firstVertex: Int? { 0 }
                    func vertices() -> AnySequence<Int> { AnySequence(0..<5) }
                }
            """)
            for package in (base, pr):
                sources = package / "Sources/Graphs"
                sources.mkdir(parents=True)
                (package / "Package.swift").write_text("""// swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", targets: [.target(name: "Graphs")])
                """)
                source = """
                    public protocol VertexListGraph {
                        associatedtype Vertices: Sequence<Int>
                        func vertices() -> Vertices
                        var firstVertex: Int? { get }
                    }
                    extension VertexListGraph where Vertices: Collection {
                        public var firstVertex: Int? { vertices().first }
                    }
                """
                if package == pr:
                    source = source.replace("func vertices()", """
                        var vertexCount: Int { get }
                        func isEmpty() -> Bool
                        func vertices()""") + """
                        extension VertexListGraph where Vertices: Collection {
                            public var vertexCount: Int { vertices().count }
                            public func isEmpty() -> Bool { vertices().isEmpty }
                        }
                        extension VertexListGraph {
                            public func isEmpty() -> Bool { vertices().first(where: { _ in true }) == nil }
                        }
                        public protocol NewGraph: VertexListGraph { var order: Int { get } }
                        extension NewGraph where Vertices: Collection {
                            public var order: Int { vertices().count }
                        }
                    """
                (sources / "Graphs.swift").write_text(source)

            edits, warnings, _ = compare(base, pr, configurations={"default": TRAITS["default"]})["Default"]
            for package in (base, pr):
                result = subprocess.run(["swiftc", "-typecheck", "-I", modules(package), client],
                                        capture_output=True, text=True)
                self.assertEqual(result.returncode == 0, package == base, result.stderr)
                if package == pr:
                    self.assertIn("vertexCount", result.stderr)
            problems = check("default", edits, warnings, [], set())
            self.assertTrue(any("vertexCount" in problem for problem in problems), problems)
            self.assertTrue(all("vertexCount" in problem for problem in problems), problems)
            self.assertEqual(check("default", edits, warnings, [
                dict(client="vertices", traits=["default"], reason="Test", migration="Count vertices",
                     edits=edits, warnings=warnings)
            ], {"vertices"}), [])

    @unittest.skipUnless(shutil.which("swift-api-digester") or sys.platform == "darwin", "requires a Swift toolchain")
    def test_new_requirement_needs_a_default_on_every_supported_platform(self):
        with tempfile.TemporaryDirectory() as root:
            base, pr = Path(root) / "base", Path(root) / "pr"
            client = Path(root) / "Client.swift"
            client.write_text("import Graphs\nstruct Roads: Graph {}\n")
            for package in (base, pr):
                sources = package / "Sources/Graphs"
                sources.mkdir(parents=True)
                (package / "Package.swift").write_text("""// swift-tools-version: 6.2
                    import PackageDescription
                    let package = Package(name: "Graphs", targets: [.target(name: "Graphs")])
                """)
                (sources / "Graphs.swift").write_text("public protocol Graph {}" if package == base else """
                    public protocol Graph {
                        var vertexCount: Int { get }
                        @available(macOS 98, *) func vertices()
                        @available(macOS 99, *) func edges()
                    }
                    @available(macOS 99, *)
                    extension Graph {
                        public var vertexCount: Int { 0 }
                        public func vertices() {}
                        public func edges() {}
                    }
                """)

            edits, warnings, _ = compare(base, pr, configurations={"default": TRAITS["default"]})["Default"]
            for package in (base, pr):
                result = subprocess.run(["swiftc", "-typecheck", "-I", modules(package), client],
                                        capture_output=True, text=True)
                self.assertEqual(result.returncode == 0, package == base or sys.platform != "darwin", result.stderr)
                if result.returncode:
                    self.assertIn("vertexCount", result.stderr)
                    self.assertIn("vertices()", result.stderr)
            problems = check("default", edits, warnings, [], set())
            self.assertTrue(any("vertexCount" in problem for problem in problems), problems)
            self.assertTrue(any("vertices()" in problem for problem in problems), problems)
            self.assertFalse(any("edges()" in problem for problem in problems), problems)

    def test_implied_conformances_are_shown_only_without_another_constraint(self):
        def conformances(*protocols):
            return [dict(kind="conformance", lhs="T", rhs=name) for name in protocols]

        for protocols, expected in [
            (("Copyable", "Escapable", "Hashable"), "extension Grid where T : Hashable"),
            (("Copyable", "Escapable"), "extension Grid where T : Copyable, T : Escapable"),
            ((), "extension Grid"),
        ]:
            self.assertEqual(constrained("extension Grid", conformances(*protocols)), expected)
        other = [dict(kind="conformance", lhs="Key", rhs="Hashable")]
        self.assertEqual(constrained("extension Grid", conformances("Copyable") + other),
                         "extension Grid where Key : Hashable, T : Copyable")

    def test_ambiguous_overloads_are_not_arbitrarily_paired(self):
        def overloads(*types):
            return {("Graph", "func", "add(_:)"): {f"func add(_ x: {t})" for t in types}}

        before = overloads("String", "UInt", "Int")
        after = overloads("String", "Float", "Double")
        diff = changes(before, after)
        self.assertEqual(len(diff), 4)
        self.assertFalse(any(old and new for _, old, new in diff))

    def test_independent_conditional_conformances_keep_their_own_reviews(self):
        key = ("View", "conformance", "Graph")
        base = "extension View : Graph"
        previous = base + " where Base : AdjacencyGraph"
        extra = base + " where Base : BipartiteGraph"
        edits = changes({key: {base, previous}}, {key: {base, extra}})
        removal, addition = ("View", previous, ""), ("View", "", extra)
        self.assertEqual(edits, [removal, addition])
        review = dict(client="views", traits=["core"], reason="Derived adjacency",
                      migration="Keep existing calls", edits=[removal], warnings=[])
        self.assertFalse(check("core", edits, [], [review], {"views"}))
        self.assertTrue(check("core", edits, [], [], {"views"}))
        # A change to the sole conformance still needs an exact replacement.
        self.assertEqual(changes({key: {previous}}, {key: {extra}}), [("View", previous, extra)])

    def test_empty_report(self):
        report = render({"Default": ([], [], {}), "All": ([], [], {})})
        self.assertIn("No public API changes", report)
        self.assertIn("No breaking changes detected", report)

    @patch("api_diff.compare")
    def test_only_clean_comparisons_suppress_the_comment(self, compare_modules):
        for edits, diagnostics, expected in [
            ([], [], "false"),
            ([("Grid", "", "func path()")], [], "true"),
            ([], ["func Grid.path() has been removed"], "true"),
        ]:
            with self.subTest(expected=expected), tempfile.TemporaryDirectory() as root:
                output = Path(root) / "output"
                compare_modules.return_value = {"Default": ([], [], {}), "All": (edits, diagnostics, {})}
                with patch("sys.stdout", new=io.StringIO()) as summary:
                    main(["base", "pr", "--github-output", str(output)])
                self.assertIn("## Public API changes", summary.getvalue())
                self.assertEqual(output.read_text(), f"has_changes={expected}\n")

    @patch("api_diff.sys.stderr", new=io.StringIO())
    @patch("api_diff.subprocess.run")
    def test_digester_diagnostics(self, run):
        removal = "func Graph.visit(error:) has been removed"
        run.return_value = subprocess.CompletedProcess([], 0, stderr=f"<unknown>:0: warning: API breakage: {removal}\n")
        self.assertEqual(diagnose([]), [removal])
        run.return_value = subprocess.CompletedProcess([], 0, stderr="<unknown>:0: error: missing required module")
        with self.assertRaises(RuntimeError):
            diagnose([])

    def test_bounded_report_keeps_diagnostics_and_closes_fences(self):
        diff = [("Graph", "", f"func test{i}()") for i in range(5000)]
        report = render({"Default": (diff, ["var Graph.x has been removed"], {}), "All": ([], [], {})})
        self.assertLess(len(report.encode()), 60000)
        self.assertIn("5000 added", report)
        self.assertIn("var Graph.x has been removed", report)
        self.assertIn("omitted", report)
        self.assertEqual(report.count("```") % 2, 0)

    def test_renamed_types_leave_only_real_changes(self):
        renames = {"Search": "BFS", "Run": "BFSVisits", "Run.Result": "BFSVisits.Visit", "Run.Event": "BFS.Event"}
        release = {
            ("Graphs", "swift.struct", "Search"): {"struct Search<Graph>"},
            ("Graphs", "swift.struct", "Run"): {"struct Run<Graph>"},
            ("Search", "swift.typealias", "Event"): {"typealias Event = Run<Graph>.Event"},
            ("Search", "swift.method", "search(in:)"): {"func search(in graph: Graph) -> Run<Graph>"},
            ("Run", "swift.struct", "Result"): {"struct Result"},
            ("Run", "swift.enum", "Event"): {"enum Event"},
            ("Run.Result", "swift.property", "depth"): {"var depth: Int"},
            ("Run.Event", "swift.enum.case", "examined(_:)"): {"case examined(Run<Graph>.Result)"},
        }
        proposal = {
            ("Graphs", "swift.struct", "BFS"): {"struct BFS<Graph>"},
            ("Graphs", "swift.struct", "BFSVisits"): {"struct BFSVisits<Graph>"},
            ("BFS", "swift.method", "search(in:)"): {"func search(in graph: Graph) -> BFSVisits<Graph>"},
            ("BFSVisits", "swift.struct", "Visit"): {"struct Visit"},
            ("BFS", "swift.enum", "Event"): {"enum Event"},
            ("BFSVisits.Visit", "swift.property", "depth"): {"var depth: UInt"},
            ("BFS.Event", "swift.enum.case", "examined(_:)"): {"case examined(BFSVisits<Graph>.Visit)"},
        }
        self.assertEqual(changes(renamed(release, renames), proposal), [("BFSVisits.Visit", "var depth: Int", "var depth: UInt")])
        with self.assertRaisesRegex(ValueError, "Runs"):
            renamed(release, {**renames, "Runs": "Visits"})

    def test_rename_without_types_is_an_identity(self):
        self.assertEqual(rename("Search<Graph>.Result", {}), "Search<Graph>.Result")

    def test_rename_matches_literal_type_names(self):
        self.assertEqual(rename("Search", {"Search(": "BFS"}), "Search")

    def test_rename_follows_generic_arguments_and_swapped_names(self):
        renames = {"Cost": "CostVisits", "CostSearch": "Cost", "Cost.Event": "Cost.Event"}
        for old, new in (
            ("CostSearch<G, (Int) -> W>", "Cost<G, (Int) -> W>"),
            ("Cost<Cost<G>.Event>.Iterator", "CostVisits<Cost<G>.Event>.Iterator"),
            ("Graphs.Cost<G>", "Graphs.CostVisits<G>"),
            ("Edge.Cost, Costs, lowCost", "Edge.Cost, Costs, lowCost"),
        ):
            with self.subTest(old=old):
                self.assertEqual(rename(old, renames), new)

    def test_diagnostics_that_only_follow_from_a_rename_are_covered(self):
        renames, published = {"Search": "BFS", "Tour": "Path"}, {"Search", "Tour", "Path", "Graph"}
        for covered in ("struct Search has been removed", "func Search.search(in:) has been removed",
                        "enumelement BFS.Event.examined has been added as a new enum case",
                        "func Graph.bfs() has return type change from Graphs.Search<Self> to Graphs.BFS<Self>"):
            self.assertTrue(follows(covered, renames, published), covered)
        for real in ("struct Path.Result has been removed", "func Graph.bfs() has been removed", "func BFSLike.run() has been removed",
                     "func Graph.bfs() has return type change from Graphs.Search<Self> to Graphs.DFS<Self>"):
            self.assertFalse(follows(real, renames, published), real)


if __name__ == "__main__":
    unittest.main()

import Graphs
import Testing

struct GraphDifferenceTests {
    private struct Module: Equatable { var version: Int }

    private let old = WeightedGraph<String, Int>(edges: [("App", "Core", 3), ("App", "Legacy", 1), ("Feed", "Core", 2)])
    private let new = WeightedGraph<String, Int>(edges: [("App", "Core", 5), ("Feed", "Core", 2), ("App", "Settings", 1)])

    @Test func addedRemovedAndChangedEdgesAreListed() {
        let changes = new.difference(from: old)
        #expect(changes.vertices.map(\.key) == ["Legacy", "Settings"])
        #expect(changes.vertices.map(\.kind) == [.removed, .added])
        #expect(changes.edges.map { "\($0.source) → \($0.destination)" } == ["App → Legacy", "App → Core", "App → Settings"])
        #expect(changes.edges.map(\.kind) == [.removed, .changed, .added])
        #expect(changes.edges.map(\.old) == [1, 3, nil])
        #expect(changes.edges.map(\.new) == [nil, 5, 1])
        #expect(!changes.isEmpty)
    }

    @Test func aDifferencePrintsLikeAPatch() {
        #expect(
            new.difference(from: old).description == """
                - Legacy
                + Settings
                - App → Legacy: 1
                ~ App → Core: 3 → 5
                + App → Settings: 1
                """
        )
        #expect(old.difference(from: old).description == "No changes")
    }

    @Test func theOrderOfVerticesAndEdgesDoesNotMatter() {
        let reordered = WeightedGraph<String, Int>(edges: [("Feed", "Core", 2), ("App", "Legacy", 1), ("App", "Core", 3)])
        #expect(reordered.difference(from: old).isEmpty)
    }

    @Test func changedVertexValuesAreListed() {
        var modules = KeyedGraph<String, Module, Int>()
        modules["App"] = Module(version: 1)
        modules["Core"] = Module(version: 4)
        modules.addEdge(from: "App", to: "Core", value: 1)
        var updated = modules
        updated["Core"]?.version = 5
        updated["Feed"] = Module(version: 1)
        let changes = updated.difference(from: modules)
        #expect(changes.edges.isEmpty)
        #expect(changes.vertices.map(\.key) == ["Core", "Feed"])
        #expect(changes.vertices.map(\.old?.version) == [4, nil])
        #expect(changes.vertices.map(\.new?.version) == [5, 1])
        #expect(modules.applying(changes).map { updated.difference(from: $0).isEmpty } == true)
    }

    @Test func edgesWithoutValuesWork() {
        var modules = KeyedGraph<String, Module, Void>()
        modules["App"] = Module(version: 1)
        modules["Core"] = Module(version: 4)
        var linked = modules
        linked.addEdge(from: "App", to: "Core", value: ())
        #expect(linked.difference(from: modules).description == "+ App → Core")
        #expect(modules.difference(from: linked).description == "- App → Core")

        let before = InlineGraph(edges: [("App", "Core"), ("App", "Feed")])
        let after = InlineGraph(edges: [("App", "Core"), ("Feed", "Core")])
        #expect(
            after.difference(from: before).description == """
                - App → Feed
                + Feed → Core
                """
        )
        let patched = before.applying(after.difference(from: before))
        #expect(patched.map { after.difference(from: $0).isEmpty } == true)
        #expect(after.applying(after.difference(from: before)) == nil)
    }

    /// Two of three parallel edges stay. The third one changes instead of being removed and added.
    @Test func parallelEdgesAreMatchedByValue() {
        let before = WeightedGraph<String, Int>(edges: [("A", "B", 1), ("A", "B", 2), ("A", "B", 2)])
        let after = WeightedGraph<String, Int>(edges: [("A", "B", 2), ("A", "B", 3), ("A", "B", 1), ("A", "B", 4)])
        let changes = after.difference(from: before)
        #expect(changes.edges.map(\.old) == [2, nil])
        #expect(changes.edges.map(\.new) == [3, 4])
    }

    @Test func aPatchOnlyAppliesWhereItFits() {
        let changes = new.difference(from: old)
        #expect(old.applying(changes) != nil)
        // The edges it removes or changes are missing, or have other values.
        #expect(new.applying(changes) == nil)
        #expect(WeightedGraph<String, Int>().applying(changes) == nil)
        var edited = old
        edited.addEdge(from: "Legacy", to: "Core", value: 1)
        // Removing Legacy would silently remove this edge too.
        #expect(edited.applying(changes) == nil)
        // Other edits are fine.
        var extended = old
        extended.addEdge(from: "Feed", to: "Images", value: 7)
        #expect(extended.applying(changes)?.edgeCount == 4)
    }

    private func contents(_ graph: WeightedGraph<Int, Int>) -> [String] {
        (graph.vertices().map { "\($0)" } + graph.edges().map { "\($0.source) \($0.destination) \(graph[$0])" }).sorted()
    }

    @Test func applyingADifferenceGivesTheNewGraph() throws {
        for _ in 0 ..< 200 {
            func random() -> WeightedGraph<Int, Int> {
                let count = Int.random(in: 1 ... 6)
                return WeightedGraph(
                    vertices: (0 ..< 7).filter { _ in Bool.random() },
                    edges: (0 ..< Int.random(in: 0 ... 14)).map { _ in
                        (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count), Int.random(in: 0 ... 2))
                    }
                )
            }
            let (old, new) = (random(), random())
            let changes = new.difference(from: old)
            #expect(contents(try #require(old.applying(changes))) == contents(new))
            #expect(contents(try #require(new.applying(changes.reversed))) == contents(old))
            #expect(changes.isEmpty == (contents(old) == contents(new)))
            // No edge is both removed and added between the same vertices.
            let pairs = Dictionary(grouping: changes.edges) { [$0.source, $0.destination] }
            #expect(pairs.values.allSatisfy { !$0.contains { $0.kind == .added } || !$0.contains { $0.kind == .removed } })
            #expect(changes.edges.allSatisfy { $0.old != $0.new })
        }
    }
}

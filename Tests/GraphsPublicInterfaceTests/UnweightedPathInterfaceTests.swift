import Graphs
import Testing

struct UnweightedPathInterfaceTests {
    @Test func fewestEdges() throws {
        let graph = InlineGraph(edges: [(0, 0), (0, 1), (0, 2), (1, 3), (3, 4), (2, 4), (4, 0), (5, 6)])
        let path = try #require(graph.shortestPath(from: 0, to: 4))
        #expect(path.vertices == [0, 2, 4])
        #expect(path.edges.map(\.source) == [0, 2])
        #expect(path.edges.map(\.destination) == [2, 4])
        #expect(graph.shortestPath(from: 0, to: 5, using: .bfs()) == nil)
        #expect(graph.shortestPath(from: 4, to: 4)?.vertices == [4])
        #expect(graph.shortestPath(from: 0, until: { $0 == 3 || $0 == 2 })?.vertices == [0, 2])
    }

    @Test func honorsTraversalPoliciesAndEvents() {
        let graph = InlineGraph(edges: [("a", "b"), ("a", "c"), ("b", "d"), ("c", "d")])
        var seen: [String] = []
        let path = graph.shortestPath(
            from: "a",
            until: { $0 == "d" },
            using: .bfs().allowingTraversal { _, to in to != "b" }.observing {
                if case .vertexExamined(let vertex) = $0 { seen.append(vertex) }
            }
        )
        #expect(seen == ["a", "c", "d"])
        #expect(path?.vertices == seen)
    }

    @Test func lazyGraphStopsBeforeExpandingTheGoal() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (v: Int) in
            expanded.append(v)
            return [v + 1]
        }
        #expect(graph.shortestPath(from: 0, to: 2, using: .bfs())?.vertices == [0, 1, 2])
        #expect(expanded == [0, 1])
    }
}

import Graphs
import Testing

/// Printing a visit shows where the search is, not every label it has stored so far.
struct VisitDescriptionTests {
    private let roads = WeightedGraph<String, UInt> {
        ("A", "B", 4)
        ("A", "C", 9)
        ("B", "C", 2)
    }

    private func texts(_ visits: some Sequence) -> [String] { visits.map { "\($0)" } }

    @Test func unweightedVisitsShowTheirDepth() {
        #expect(texts(roads.search(from: "A", using: .bfs())) == ["A (0)", "B (1)", "C (1)"])
        #expect(texts(roads.search(from: "B", using: .dfs())) == ["C (1)", "B (0)"], "A depth-first visit comes after its descendants")
    }

    @Test func severalSourcesShowTheNearestOne() {
        #expect(texts(roads.search(fromAnyOf: ["B", "A"], using: .bfs())) == ["B (0) from B", "A (0) from A", "C (1) from B"])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedVisitsShowTheirDistance() {
            let nearest = ["A (0)", "B (4)", "C (6)"]
            #expect(texts(roads.search(from: "A", using: .dijkstra(weight: .value))) == nearest)
            #expect(texts(roads.search(from: "A", using: .uniformCostSearch(weight: .value))) == nearest)
            #expect(texts(roads.search(from: "A", using: .aStar(weight: .value, heuristic: .uniform(0)))) == nearest)
            #expect(texts(roads.search(from: "A", using: .dial(maximumEdgeWeight: 9, weight: .value { Int($0) }))) == nearest)
        }
    #endif
}

import Foundation
import Testing

@testable import Graphs

struct GraphEqualityTests {
    @Test func theOrderOfVerticesAndEdgesDoesNotMatter() {
        let one = WeightedGraph(edges: [("A", "B", 1), ("A", "C", 2), ("B", "C", 3)])
        let two = WeightedGraph(edges: [("B", "C", 3), ("A", "C", 2), ("A", "B", 1)])

        #expect(one == two)
        #expect(InlineGraph(edges: [("A", "B"), ("A", "C")]) == InlineGraph(edges: [("A", "C"), ("A", "B")]))
    }

    @Test func differencesInStructureOrValuesAreFound() {
        let graph = WeightedGraph(edges: [("A", "B", 1), ("A", "C", 2)])

        #expect(graph != WeightedGraph(edges: [("A", "B", 1), ("A", "C", 9)]))
        #expect(graph != WeightedGraph(edges: [("A", "B", 1), ("C", "A", 2)]))
        #expect(graph != WeightedGraph(edges: [("A", "B", 1)]))
        #expect(graph != WeightedGraph(vertices: ["Island"], edges: [("A", "B", 1), ("A", "C", 2)]))
        #expect(InlineGraph(edges: [("A", "B")]) != InlineGraph(edges: [("B", "A")]))
        #expect(InlineGraph(edges: [("A", "B")]) != InlineGraph(vertices: ["Island"], edges: [("A", "B")]))
    }

    @Test func parallelEdgesAreCounted() {
        let one = WeightedGraph(edges: [("A", "B", 1), ("A", "B", 1), ("A", "B", 2)])
        let same = WeightedGraph(edges: [("A", "B", 2), ("A", "B", 1), ("A", "B", 1)])
        let other = WeightedGraph(edges: [("A", "B", 1), ("A", "B", 2), ("A", "B", 2)])

        #expect(one == same)
        #expect(one != other)
        #expect(InlineGraph(edges: [("A", "B"), ("A", "B")]) != InlineGraph(edges: [("A", "B")]))
    }

    @Test func descriptorsDoNotMatter() throws {
        var edited = WeightedGraph(edges: [("A", "B", 1), ("A", "C", 2)])
        edited.removeEdges(from: "A", to: "B")
        edited.addEdge(from: "A", to: "B", value: 1)

        #expect(edited == WeightedGraph(edges: [("A", "B", 1), ("A", "C", 2)]))
        #expect(try JSONDecoder().decode(WeightedGraph<String, Int>.self, from: JSONEncoder().encode(edited)) == edited)
    }

    @Test func vertexValuesAreCompared() {
        var one = KeyedGraph<String, Int, String>()
        one["App"] = 1
        one["Core"] = 4
        one.addEdge(from: "App", to: "Core", value: "build")
        var two = one
        #expect(one == two)

        two["Core"] = 5
        #expect(one != two)
        two["Core"] = 4
        two.addEdge(from: "App", to: "Core", value: "test")
        #expect(one != two)
    }

    @Test func equalityMatchesSortedEdgeLists() {
        var random = SystemRandomNumberGenerator()
        for _ in 0 ..< 200 {
            let edges = (0 ..< 6).map { _ in
                (Int.random(in: 0 ..< 3, using: &random), Int.random(in: 0 ..< 3, using: &random), Int.random(in: 0 ..< 2, using: &random))
            }
            var changed = edges.shuffled()
            if Bool.random() { changed[0].2 = 1 - changed[0].2 }
            func sorted(_ edges: [(Int, Int, Int)]) -> [[Int]] { edges.map { [$0.0, $0.1, $0.2] }.sorted { $0.lexicographicallyPrecedes($1) } }

            let equal = WeightedGraph(vertices: [0, 1, 2], edges: edges) == WeightedGraph(vertices: [2, 0, 1], edges: changed)
            #expect(equal == (sorted(edges) == sorted(changed)))
        }
    }
}

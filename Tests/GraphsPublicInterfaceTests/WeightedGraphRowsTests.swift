import Graphs
import Testing

/// Edges that arrive at run time build the same graph as a literal.
struct WeightedGraphRowsTests {
    private struct Leg {
        let from, to: String
        let minutes: UInt
    }

    @Test func buildsFromAnArray() {
        let legs = [Leg(from: "A", to: "B", minutes: 4), Leg(from: "A", to: "B", minutes: 3), Leg(from: "B", to: "C", minutes: 5)]
        let trains = WeightedGraph(vertices: ["D"], edges: legs.map { ($0.from, $0.to, $0.minutes) })
        #expect(Array(trains.vertices()) == ["D", "A", "B", "C"])
        #expect(trains.edges(from: "A", to: "B").map { trains[$0] } == [4, 3])
        #expect(trains.shortestDistance(from: "A", to: "C", using: .bfs()) == 2)
    }

    @Test func buildsFromAnySequence() {
        let line = WeightedGraph(edges: (0 ..< 3).lazy.map { ($0, $0 + 1, Double($0) / 2) })
        #expect(line.edges().map { line[$0] } == [0, 0.5, 1])

        var next = 0
        let counted = WeightedGraph(
            edges: AnyIterator<(Int, Int, Int)> {
                defer { next += 1 }
                return next < 2 ? (next, next + 1, next * 10) : nil
            }
        )
        #expect(counted.edges().map { counted[$0] } == [0, 10])
    }

    @Test func acceptsALiteral() {
        let roads = WeightedGraph<String, UInt>(edges: [("A", "B", 4), ("B", "C", 2)])
        #expect(roads.edgeCount == 2)
        let empty = WeightedGraph<String, UInt>(vertices: ["A"], edges: [])
        #expect(empty.vertexCount == 1 && empty.edgeCount == 0)
    }

    @Test func rebuildsAFilteredGraph() {
        let roads = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("B", "C", 2)
            ("A", "C", 9)
        }
        let open = roads.filterVertices { $0 != "B" }
        let copy = WeightedGraph(vertices: Array(open.vertices()), edges: open.edges().map { ($0.source, $0.destination, roads[$0]) })
        #expect(Array(copy.vertices()) == ["A", "C"])
        #expect(copy.edges().map { copy[$0] } == [9])
    }
}

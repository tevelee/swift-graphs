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

    @Test func listsVerticesBeforeNewEndpoints() {
        let keys = AnyIterator([3, 1, 3, 0].makeIterator())
        let graph = WeightedGraph(vertices: keys, edges: [(0, 2, 5), (0, 2, 4)])
        #expect(Array(graph.vertices()) == [3, 1, 0, 2])
        #expect(graph.edges(from: 0, to: 2).map { graph[$0] } == [5, 4])

        let built = WeightedGraph(vertices: 0 ..< 4) { (0, 4, 7) }
        #expect(Array(built.vertices()) == [0, 1, 2, 3, 4])
        #expect(built.edges().map { built[$0] } == [7])
    }

    @Test func acceptsALiteral() {
        let roads = WeightedGraph<String, UInt>(edges: [("A", "B", 4), ("B", "C", 2)])
        #expect(roads.edgeCount == 2)
        let empty = WeightedGraph<String, UInt>(vertices: ["A"], edges: [])
        #expect(empty.vertexCount == 1 && empty.edgeCount == 0)
    }

    @Test func literalTriplesUseTheDeclaredKeyAndWeightTypes() {
        typealias Line = WeightedGraph<Int?, UInt?>
        let line = Line(edges: [(nil, 1, 4), (1, 2, nil)])
        let network = Line(vertices: [3, nil], edges: [(nil, 1, 4), (1, 2, nil)])
        #expect(Array(line.vertices()) == [nil, 1, 2])
        #expect(Array(network.vertices()) == [3, nil, 1, 2])
        #expect(line.edges().map { line[$0] } == [4, nil])
        #expect(network.edges().map { network[$0] } == [4, nil])
    }

    @Test func savesArrayFactoriesAlongsideTheBuilder() {
        typealias Line = WeightedGraph<Int, UInt>
        typealias Row = (source: Int, destination: Int, weight: UInt)
        let fromRows: ([Row]) -> Line = Line.init(edges:)
        let withVertices: ([Int], [Row]) -> Line = Line.init(vertices:edges:)
        let build = Line.init(edges:)
        let rows: [Row] = [(1, 2, 4), (1, 2, 3)]
        let graph = withVertices([3], rows)
        #expect(Array(graph.vertices()) == [3, 1, 2])
        #expect(graph.edges(from: 1, to: 2).map { graph[$0] } == [4, 3])
        #expect(fromRows(rows) == build { [(1, 2, 4), (1, 2, 3)] })
    }

    @Test func rebuildsAFilteredGraph() {
        let roads = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("B", "C", 2)
            ("A", "C", 9)
        }
        let open = roads.filterVertices { $0 != "B" }
        let copy = WeightedGraph(vertices: open.vertices(), edges: open.edges().map { ($0.source, $0.destination, roads[$0]) })
        #expect(Array(copy.vertices()) == ["A", "C"])
        #expect(copy.edges().map { copy[$0] } == [9])
    }

    @Test func looksUpEachEndpointOnce() {
        // Building a graph must hash no more keys than adding the same edges one at a time.
        final class Counter { var hashes = 0 }
        struct Station: Hashable {
            let id: Int
            let counter: Counter
            static func == (lhs: Station, rhs: Station) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                counter.hashes += 1
                hasher.combine(id)
            }
        }
        let counter = Counter()
        let rows = (0 ..< 200).map { (Station(id: $0 % 40, counter: counter), Station(id: $0 * 7 % 40, counter: counter), $0) }

        var edited = WeightedGraph<Station, Int>()
        for (source, destination, value) in rows { edited.addEdge(from: source, to: destination, value: value) }
        let editing = counter.hashes

        counter.hashes = 0
        let built = WeightedGraph(edges: rows)
        let building = counter.hashes
        #expect(built.edgeCount == edited.edgeCount)
        #expect(built.vertexCount == edited.vertexCount)
        #expect(building == editing)
    }
}

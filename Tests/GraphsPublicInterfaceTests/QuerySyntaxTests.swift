import Graphs
import Testing

struct QuerySyntaxTests {
    @Test func oneSource() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        let start = graph.from(0)
        #expect(start.shortestPath(to: 2)?.vertices == graph.shortestPath(from: 0, to: 2)?.vertices)
        #expect(start.shortestPath(to: 3) == nil)
        #expect(start.shortestPath(until: { $0 == 1 })?.vertices == [0, 1])
        #expect(start.shortestDistances() == graph.shortestDistances(from: 0))
        #expect(start.reachableVertices() == [0, 1, 2])
        var observed: [Int] = []
        let route = start.shortestPath(to: 2, using: .bfs().observing(.vertexExamined) { observed.append($0) })
        #expect(route?.vertices == [0, 1, 2])
        #expect(!observed.isEmpty)
    }

    @Test func severalSources() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        let starts = [0, 3, 3]
        let nearest = graph.fromAnyOf(starts)
        #expect(graph.shortestPath(fromAnyOf: starts, to: 2)?.vertices == nearest.shortestPath(to: 2)?.vertices)
        #expect(graph.shortestPath(fromAnyOf: starts, until: { $0 == 2 }, using: .bfs())?.vertices == [3, 2])
        #expect(graph.shortestPath(fromAnyOf: [], to: 2) == nil)
        #expect(graph.shortestDistance(fromAnyOf: starts, to: 2, using: .bfs()) == 1)
        #expect(graph.unweightedDistances(fromAnyOf: starts) == nearest.shortestDistances())
        #expect(graph.reachableVertices(fromAnyOf: starts) == nearest.reachableVertices())
        let singlePass = AnyIterator(starts.makeIterator())
        let query = graph.fromAnyOf(singlePass)
        #expect(query.shortestDistances(using: .bfs()) == [0: 0, 1: 1, 2: 1, 3: 0])
    }

    @Test func savedWriterTypes() {
        typealias Network = WeightedGraph<Int, Int>
        typealias Hops = DictionaryPropertyMap<Int, Int?>
        let graph = Network { (0, 1, 1) }
        let write: ([Int], inout Hops, BreadthFirstSearch<Network>) -> Void = graph.shortestDistances(fromAnyOf:storingIn:using:)
        let check: ([Int], inout Hops, BreadthFirstSearch<Network>) -> Bool = graph.shortestDistances(fromAnyOf:storingIn:using:)
        var first = Hops(defaultValue: nil)
        var second = Hops(defaultValue: nil)
        write([0], &first, .bfs())
        #expect(check([0], &second, .bfs()))
        #expect(first[1] == 1 && second[1] == 1)
    }

    @Test func tablesAndRows() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let table = graph.shortestPathsForAllPairs(using: .bfs().allPairs())
        #expect(table.distances == graph.allPairs.shortestPaths(repeating: .bfs()).distances)
        let rows = graph.distanceRows(using: .bfs()).map(\.distances)
        #expect(rows == graph.allPairs.distanceRows(using: .bfs()).map(\.distances))
        let paths = graph.shortestPathRows(using: .bfs()).map(\.distances)
        #expect(paths == graph.allPairs.shortestPathRows(using: .bfs()).map(\.distances))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightsSurviveForwarding() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 2, 9)
                (0, 1, 1)
                (1, 2, 2)
            }
            #expect(graph.from(0).shortestPath(to: 2)?.vertices == [0, 2])
            #expect(graph.from(0).shortestPath(to: 2, weight: .value)?.vertices == [0, 1, 2])
            #expect(graph.from(0).shortestDistance(to: 2, weight: .value) == 3)
            #expect(graph.shortestPath(fromAnyOf: [0], to: 2, weight: .value)?.vertices == [0, 1, 2])
            #expect(graph.shortestDistances(fromAnyOf: [0], weight: .value)[2] == 3)
            #expect(graph.shortestPathsForAllPairs(weight: .value).distances == graph.allPairs.shortestPaths(weight: .value).distances)
        }
    #endif
}

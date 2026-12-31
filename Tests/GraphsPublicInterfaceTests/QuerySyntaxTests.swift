import Graphs
import Testing

struct QuerySyntaxTests {
    @Test func oneSource() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        #expect(graph.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
        #expect(graph.shortestPath(from: 0, to: 3) == nil)
        #expect(graph.shortestPath(from: 0, until: { $0 == 1 })?.vertices == [0, 1])
        #expect(graph.shortestDistances(from: 0) == [0: 0, 1: 1, 2: 2])
        #expect(graph.reachableVertices(from: 0) == [0, 1, 2])
        var observed: [Int] = []
        let route = graph.shortestPath(from: 0, to: 2, using: .bfs().observing(.vertexExamined) { observed.append($0) })
        #expect(route?.vertices == [0, 1, 2])
        #expect(!observed.isEmpty)
    }

    @Test func severalSources() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        let starts = [0, 3, 3]
        #expect(graph.shortestPath(fromAnyOf: starts, to: 2)?.vertices == [3, 2])
        #expect(graph.shortestPath(fromAnyOf: starts, until: { $0 == 2 }, using: .bfs())?.vertices == [3, 2])
        #expect(graph.shortestPath(fromAnyOf: [], to: 2) == nil)
        #expect(graph.shortestDistance(fromAnyOf: starts, to: 2, using: .bfs()) == 1)
        #expect(graph.shortestDistances(fromAnyOf: starts) == [0: 0, 1: 1, 2: 1, 3: 0])
        #expect(graph.reachableVertices(fromAnyOf: starts) == [0, 1, 2, 3])
        let singlePass = AnyIterator(starts.makeIterator())
        #expect(graph.shortestDistances(fromAnyOf: singlePass, using: .bfs()) == [0: 0, 1: 1, 2: 1, 3: 0])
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
        #expect(table.distances == graph.shortestPathsForAllPairs(repeating: .bfs()).distances)
        let rows = graph.distanceRows(using: .bfs()).map(\.distances)
        #expect(rows.count == 3)
        let paths = graph.shortestPathRows(using: .bfs()).map(\.distances)
        #expect(paths.count == rows.count)
        for (row, path) in zip(rows, paths) {
            for (vertex, distance) in row { #expect(path[vertex] == .finite(distance)) }
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func explicitWeightsSelectCheaperRoutes() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 2, 9)
                (0, 1, 1)
                (1, 2, 2)
            }
            #expect(graph.shortestPath(from: 0, to: 2)?.vertices == [0, 2])
            #expect(graph.shortestPath(from: 0, to: 2, weight: .value)?.vertices == [0, 1, 2])
            #expect(graph.shortestDistance(from: 0, to: 2, weight: .value) == 3)
            #expect(graph.shortestPath(fromAnyOf: [0], to: 2, weight: .value)?.vertices == [0, 1, 2])
            #expect(graph.shortestDistances(fromAnyOf: [0], weight: .value)[2] == 3)
            #expect(graph.shortestPath(from: 0, until: { $0 == 2 }, weight: .value)?.vertices == [0, 1, 2])
            #expect(graph.shortestDistance(from: 0, until: { $0 == 2 }, weight: .value) == 3)
            #expect(graph.shortestDistances(from: 0, weight: .value)[2] == 3)
            #expect(graph.shortestPaths(from: 0, weight: .value).distances[2] == 3)
            #expect(graph.shortestPath(fromAnyOf: [0, 1], until: { $0 == 2 }, weight: .value)?.vertices == [1, 2])
            #expect(graph.shortestDistance(fromAnyOf: [0, 1], to: 2, weight: .value) == 2)
            #expect(graph.shortestDistance(fromAnyOf: [0, 1], until: { $0 == 2 }, weight: .value) == 2)
            #expect(graph.shortestPathsForAllPairs(weight: .value).distances[0]?[2] == .finite(3))
        }
    #endif
}

extension QuerySyntaxTests {
    @Test func explicitGoalsOverrideTheSavedGoal() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        let first = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().until { $0 == 1 }
        #expect(graph.shortestPath(from: 0, using: first)?.vertices == [0, 1])
        #expect(graph.shortestDistance(from: 0, using: first) == 1)
        #expect(graph.shortestPath(from: 0, until: { $0 == 2 }, using: first)?.vertices == [0, 1, 2])
        #expect(graph.shortestDistance(from: 0, until: { $0 == 2 }, using: first) == 2)
        #expect(graph.shortestDistance(from: 0, to: 2, using: first) == 2)
        #expect(graph.shortestDistance(from: 0, to: 3) == nil)
        #expect(graph.shortestDistance(from: 0, until: { $0 == 0 }) == 0)
        #expect(!graph.hasPath(from: 0, to: 3))
    }

    @Test func searchesAndSavedRowsStartAtTheSelectedVertex() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        #expect(graph.search(from: 1).map(\.currentVertex) == [2, 1])
        #expect(graph.search(from: 1, using: .bfs()).map(\.currentVertex) == [1, 2])
        #expect(graph.reachableVertices(from: 1, using: .dfs()) == [1, 2])
        #expect(graph.shortestDistances(from: 1, using: .bfs()) == [1: 0, 2: 1])
        #expect(graph.shortestPaths(from: 1).distances == [0: .infinite, 1: .finite(0), 2: .finite(1), 3: .infinite])
        #expect(graph.shortestPaths(from: 1, using: .bfs()).distances == graph.shortestPaths(from: 1).distances)
    }

    @Test func oneSourceWritesTheSuppliedMap() {
        typealias Hops = DictionaryPropertyMap<Int, Int?>
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var row = Hops(defaultValue: nil)
        graph.shortestDistances(from: 0, storingIn: &row)
        #expect(row[2] == 2)
        var explicit = Hops(defaultValue: nil)
        let complete = graph.shortestDistances(from: 0, storingIn: &explicit, using: .bfs())
        #expect(complete && explicit[2] == 2)
        var point = Hops(defaultValue: nil)
        let distance = graph.shortestDistance(from: 0, to: 2, storingIn: &point)
        #expect(distance == 2 && point[2] == 2)
        var goal = Hops(defaultValue: nil)
        let found = graph.shortestDistance(from: 0, until: { $0 == 1 }, storingIn: &goal)
        #expect(found == 1 && goal[1] == 1)
    }

    @Test func directQueriesKeepTheNearestOrigin() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        let starts = [0, 3, 3]
        #expect(graph.search(fromAnyOf: starts, using: .bfs()).map(\.currentVertex) == [0, 3, 1, 2])
        #expect(graph.searchForest(fromAnyOf: starts, using: .bfs())?.parent(of: 2) == 3)
        #expect(graph.shortestDistances(fromAnyOf: starts, using: .bfs()) == [0: 0, 3: 0, 1: 1, 2: 1])
        #expect(graph.shortestPath(fromAnyOf: starts, to: 2, using: .bfs())?.vertices == [3, 2])
        #expect(graph.shortestPath(fromAnyOf: starts, until: { $0 == 2 })?.vertices == [3, 2])
        #expect(graph.shortestDistance(fromAnyOf: starts, until: { $0 == 2 }, using: .bfs()) == 1)
        #expect(graph.shortestDistance(fromAnyOf: starts, to: 2) == 1)
        #expect(graph.reachableVertices(fromAnyOf: starts, using: .bfs()) == [0, 1, 2, 3])
    }

    @Test func directDistancesCountHopsUnlessGivenCosts() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (3, 2, 9)
        }
        let starts = [0, 3, 3]
        #expect(graph.shortestDistance(fromAnyOf: starts, to: 2) == 1)
        #expect(graph.shortestDistance(fromAnyOf: starts, until: { $0 == 2 }) == 1)
        #expect(graph.shortestDistances(fromAnyOf: starts) == [0: 0, 1: 1, 2: 1, 3: 0])
        #expect(graph.shortestDistance(fromAnyOf: [], to: 2) == nil)
        #expect(graph.shortestDistance(fromAnyOf: [3], until: { $0 == 0 }) == nil)
        #expect(graph.shortestDistances(fromAnyOf: []).isEmpty)
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(graph.shortestDistance(fromAnyOf: starts, to: 2, weight: .value) == 2)
            #expect(graph.shortestDistance(fromAnyOf: starts, until: { $0 == 2 }, weight: .value) == 2)
            #expect(graph.shortestDistances(fromAnyOf: starts, using: .dijkstra())[2] == 2)
        #endif
    }

    @Test func directPredicateStopsAtTheFirstMatchingSource() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let starts = AnyIterator([0, 2, 1].makeIterator())
        var hops = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        let distance = graph.shortestDistance(fromAnyOf: starts, until: { $0 == 2 }, storingIn: &hops)
        #expect(distance == 0 && hops[0] == 0 && hops[2] == 0)
        #expect(hops[1] == nil && starts.next() == 1)
    }

    @Test func severalSourcesWriteOrReturnTheDistanceMap() {
        typealias Hops = DictionaryPropertyMap<Int, Int?>
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        let starts = [0, 3]
        let empty = Hops(defaultValue: nil)
        let explicit = graph.shortestDistances(fromAnyOf: starts, storingIn: empty, using: .bfs())
        let row = graph.shortestDistances(fromAnyOf: starts, storingIn: empty)
        #expect(explicit[2] == 1 && row[2] == 1)
        #expect(graph.shortestDistance(fromAnyOf: starts, to: 2, storingIn: empty) == 1)
        var all = empty
        graph.shortestDistances(fromAnyOf: starts, storingIn: &all)
        #expect(all[2] == 1 && empty[2] == nil)
        var point = empty
        let distance = graph.shortestDistance(fromAnyOf: starts, to: 2, storingIn: &point)
        #expect(distance == 1 && point[2] == 1)
    }
}

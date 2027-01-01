import Graphs
import Testing

struct BoundAllPairsTests {
    @Test func selectingRowsAndPathsDoesNotRepeatSearches() throws {
        let routes = InlineGraph(edges: [(0, 1), (1, 2), (3, 3)])
        var examined: [Int] = []
        let table = routes.shortestPathsForAllPairs(repeating: .bfs().observing(.vertexExamined) { examined.append($0) })
        let visits = examined
        #expect(!visits.isEmpty)
        #expect(table.status == .complete)
        #expect(table.distance(from: 0, to: 2) == .finite(2))
        #expect(table.distance(from: 2, to: 0) == .infinite)
        #expect(table.distance(from: 2, to: 4) == nil)
        #expect(table.hasPath(from: 0, to: 2))
        #expect(!table.hasPath(from: 2, to: 0))
        #expect(table.shortestPaths(from: 4) == nil)
        let row = try #require(table.shortestPaths(from: 0))
        #expect(row.path(to: 2)?.vertices == [0, 1, 2])
        #expect(row.tree()?.path(to: 2)?.edges == table.path(from: 0, to: 2)?.edges)
        #expect(row.shortestPath(where: { $0 == 1 || $0 == 2 })?.destination == 1)
        #expect(table.eccentricities().values == table.unbound.eccentricities().values)
        #expect(examined == visits)
    }

    @Test func manuallySavedTablesReuseTheirVertexOrder() throws {
        var opened = 0
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            opened += 1
            return vertex == 0 ? [1] : []
        }
        let edge = SimpleEdge(source: 0, destination: 1)
        let saved = AllPairsShortestPaths<Int, SimpleEdge<Int>, Int>(
            vertexOrder: [1, 0],
            distances: [0: [0: .finite(0), 1: .finite(1)], 1: [0: .infinite, 1: .finite(0)]],
            predecessors: [0: [1: edge]]
        )
        let table = BoundAllPairsPaths(graph: graph, table: saved)
        let row = try #require(table.shortestPaths(from: 0))
        #expect(row.tree()?.path(to: 1)?.edges == [edge])
        #expect(table.path(from: 0, to: 1)?.edges == [edge])
        #expect(opened == 0)
    }

    @Test func incompleteTablesHaveNoUsableRows() {
        let graph = InlineGraph(edges: [(0, 1)])
        let table = graph.shortestPathsForAllPairs(repeating: .bfs().stoppingAfterExpanding(1))
        #expect(table.status == .incomplete)
        #expect(table.shortestPaths(from: 0) == nil)
        #expect(table.path(from: 0, to: 1) == nil)
        #expect(!table.eccentricities().isComplete)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedStrategiesPreserveEdgeIdentityAndNegativeCycleStatus() {
            let graph = WeightedGraph<Int, Int>(edges: [(0, 1, 9), (0, 1, 2), (1, 2, -1)])
            let table = graph.shortestPathsForAllPairs(weight: .value)
            let other = graph.shortestPathsForAllPairs(using: .johnson(weight: .value))
            #expect(table.distance(from: 0, to: 2) == .finite(1))
            #expect(table.path(from: 0, to: 2)?.edges == other.shortestPaths(from: 0)?.path(to: 2)?.edges)
            #expect(table.path(from: 0, to: 2)?.edges.first == Array(graph.outgoingEdges(of: 0)).last)
            let cycle = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (2, 3, -2), (3, 2, 1)])
            let invalid = cycle.shortestPathsForAllPairs(using: .floydWarshall(weight: .value))
            #expect(invalid.status == .negativeCycle)
            #expect(invalid.shortestPaths(from: 0) == nil)
            #expect(!invalid.hasPath(from: 0, to: 1))
        }
    #endif
}

import Graphs
import Testing

struct SinglePassPredecessorTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        let listing = [3, 5, 2, 4, 0, 1]
        let arcs = [(0, 2), (0, 1), (0, 2), (0, 4), (1, 3), (2, 3), (2, 1), (1, 2), (5, 3)]
        var opened: [Int] = []
        var listings = 0
        var vertexCount: Int { listing.count }

        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? listing : []
        }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            defer { opened.append(vertex) }
            let edges = opened.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            return AnyIterator(edges.makeIterator())
        }
        func outDegree(of vertex: Int) -> Int { arcs.count { $0.0 == vertex } }
        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? { arcs[edge].1 }
    }

    private func check<W>(_ saved: ShortestPathsWithAllPredecessors<Int, Int, W>, in graph: Input, cycles: Bool) throws {
        let view = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        #expect(Array(view.vertices()) == [3, 2, 0, 1])
        #expect(Array(view.outgoingEdges(of: 0)) == [0, 1, 2])
        #expect(Array(view.outgoingEdges(of: 2)) == (cycles ? [5, 6] : [5]))
        #expect(view.edge(from: 0, to: 2) == 0)
        #expect(view.reachableVertices(from: 0) == [0, 1, 2, 3])
        let other = try #require(saved.predecessorSubgraph(to: 4, in: graph))
        #expect(Array(other.vertices()) == [4, 0])
        #expect(Array(other.outgoingEdges(of: 0)) == [3])
        #expect(graph.listings == 1)
        #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
    }

    @Test func breadthFirstViewsKeepParallelEdgesAndListingOrder() throws {
        let graph = Input()
        try check(graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors()), in: graph, cycles: false)
    }

    @Test func hopBoundaryDoesNotReopenExaminedRows() throws {
        let graph = Input()
        let saved = graph.shortestPaths(from: 0, using: .bfs().withinHops(1).recordingAllPredecessors())
        let view = try #require(saved.predecessorSubgraph(to: 2, in: graph))
        #expect(Array(view.vertices()) == [2, 0])
        #expect(Array(view.outgoingEdges(of: 0)) == [0, 2])
        #expect(Array(view.outgoingEdges(of: 2)).isEmpty)
        #expect(graph.opened.sorted() == [0, 1, 2, 4])
        #expect(graph.listings == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test(arguments: [false, true])
        func bucketViewsKeepZeroCostCycles(deque: Bool) throws {
            let graph = Input()
            let cost = CostDefinition<Input, Int> { edge, _ in edge >= 6 ? 0 : 1 }
            if deque {
                try check(graph.shortestPaths(from: 0, using: .zeroOneBFS(weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            } else {
                try check(graph.shortestPaths(from: 0, using: .dial(maximumEdgeWeight: 1, weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            }
        }

        @Test(arguments: [false, true])
        func priorityQueueViewsKeepZeroCostCycles(uniform: Bool) throws {
            let graph = Input()
            let cost = CostDefinition<Input, UInt> { edge, _ in edge >= 6 ? 0 : 1 }
            if uniform {
                try check(graph.shortestPaths(from: 0, using: .uniformCostSearch(weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            } else {
                try check(graph.shortestPaths(from: 0, using: .dijkstra(weight: cost).recordingAllPredecessors()), in: graph, cycles: true)
            }
        }
    #endif
}

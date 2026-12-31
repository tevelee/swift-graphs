import Graphs
import Testing

struct PredecessorListingTests {
    private final class Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
        let order: [Int]
        var listings = 0
        var rows = 0

        init(_ order: [Int]) { self.order = order }
        var vertexCount: Int { order.count }
        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((listings == 1 ? order : []).makeIterator())
        }
        func edges() -> [Int] { [1, 2] }
        func outgoingEdges(of vertex: Int) -> [Int] {
            rows += 1
            return vertex == 0 ? edges() : []
        }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { edge }
    }

    private func check(_ strategy: some SingleSourceShortestPathAlgorithm<Input, Int>) throws {
        for order in [[2, 0, 3, 1], [2, 0, 3, 1, 2]] {
            let single = Input(order)
            let saved = single.shortestPaths(from: 0, using: strategy)
            let shared = Input(order)
            let rows = Array(shared.lazy.shortestPathsForAllPairs(repeating: strategy.observing { _ in }))
            #expect(rows.map(\.source) == order.map(Optional.some))
            let row = try #require(rows.first { $0.source == 0 })
            for (graph, paths) in [(single, saved), (shared, row)] {
                let before = graph.rows
                let bound = paths.bound(to: graph)
                #expect(bound.distance(to: 1) == .finite(1))
                #expect(bound.distance(to: 3) == .infinite)
                let tree = bound.tree()
                let copy = bound.makePredecessorGraph()
                if order.count == 4 {
                    #expect(tree.map { Array($0.outgoingEdges(of: 0)) } == [2, 1])
                    #expect(copy.map { Array($0.vertices()) } == [2, 0, 1])
                } else {
                    #expect(tree == nil)
                    #expect(copy == nil)
                }
                #expect(graph.listings == 1)
                #expect(graph.rows == before)
            }
        }
    }

    @Test func breadthFirst() throws {
        try check(.bfs())
        try check(.bfs().allowingTraversal { $0.to != 3 })
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weighted() throws {
            try check(.dijkstra(weight: .uniform(Nonnegative(1))))
            try check(.uniformCostSearch(weight: .uniform(Nonnegative(1))))
            try check(.dial(maximumEdgeWeight: 1, weight: .uniform(1)))
            try check(.zeroOneBFS(weight: .uniform(1)))
            try check(.bellmanFord(weight: .uniform(1)))
            try check(.spfa(weight: .uniform(1)))
        }
    #endif

    private func checkTable(_ strategy: some ShortestPathsForAllPairsAlgorithm<Input, Int>) throws {
        for order in [[2, 0, 3, 1], [2, 0, 3, 1, 2]] {
            let graph = Input(order)
            let table = graph.shortestPathsForAllPairs(using: strategy.observing { _ in })
            let before = graph.rows
            let star = try #require(table.shortestPaths(from: 0)).bound(to: graph)
            if order.count == 4 {
                #expect(star.tree().map { Array($0.outgoingEdges(of: 0)) } == [2, 1])
                #expect(star.makePredecessorGraph().map { Array($0.vertices()) } == [2, 0, 1])
            } else {
                #expect(star.tree() == nil)
                #expect(star.makePredecessorGraph() == nil)
            }
            // The duplicate is unreachable from the isolate, so this row is valid.
            let isolate = try #require(table.shortestPaths(from: 3)).bound(to: graph)
            #expect(isolate.tree()?.root == 3)
            #expect(isolate.makePredecessorGraph()?.vertexCount == 1)
            #expect(graph.listings == 1)
            #expect(graph.rows == before)
        }
    }

    private struct Custom: SingleSourceShortestPathAlgorithm, ShortestPathsForAllPairsAlgorithm {
        typealias Graph = Input
        typealias Weight = Int
        typealias Event = Never

        // In this fixture, every reachable destination is one hop away.
        func row(from source: Int, in graph: Input) -> ([Int: Cost<Int>], [Int: Int?]) {
            var distances: [Int: Cost<Int>] = [source: .finite(0)]
            var predecessors: [Int: Int?] = [:]
            for edge in graph.outgoingEdges(of: source) {
                guard let target = graph.destination(of: edge) else { continue }
                distances[target] = .finite(1)
                predecessors[target] = edge
            }
            return (distances, predecessors)
        }

        func shortestPaths(from source: Int, in graph: Input, observation: AlgorithmObservation<Never>?) -> SingleSourceShortestPaths<Int, Int, Int> {
            let order = Array(graph.vertices())
            let (distances, predecessors) = row(from: source, in: graph)
            return .init(source: source, vertexOrder: order, distances: distances, predecessors: predecessors)
        }

        func shortestPathsForAllPairs(in graph: Input, observation: AlgorithmObservation<Never>?) -> AllPairsShortestPaths<Int, Int, Int> {
            let order = Array(graph.vertices())
            var distances: [Int: [Int: Cost<Int>]] = [:]
            var predecessors: [Int: [Int: Int?]] = [:]
            for source in order {
                (distances[source], predecessors[source]) = row(from: source, in: graph)
            }
            return .init(vertexOrder: order, distances: distances, predecessors: predecessors)
        }
    }

    @Test func customResults() throws {
        try checkTable(Custom())
        for order in [[2, 0, 3, 1], [2, 0, 3, 1, 2], [2, 0, 3]] {
            let graph = Input(order)
            let saved = graph.shortestPaths(from: 0, using: Custom().observing { _ in })
            let bound = saved.bound(to: graph)
            #expect(bound.tree().map { Array($0.outgoingEdges(of: 0)) } == (order.count == 4 ? [2, 1] : nil))
            #expect(bound.makePredecessorGraph().map { Array($0.vertices()) } == (order.count == 4 ? [2, 0, 1] : nil))
            #expect(graph.listings == 1)
            #expect(graph.rows == 1)
        }
    }

    @Test func extractedRows() throws {
        try checkTable(.bfs().allPairs())
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            try checkTable(.floydWarshall(weight: .uniform(1)))
            try checkTable(.johnson(weight: .uniform(1)))
            try checkTable(.spfa(weight: .uniform(1)).allPairs())
        #endif
    }
}

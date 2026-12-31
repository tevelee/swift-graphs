import Graphs
import Testing

@MainActor
struct IteratorExhaustionProperties {
    @Test func cancellationEndsOnlyTheInterruptedIterator() async throws {
        for spec in SmallGraphs.upTo(SmallGraphs.full ? 3 : 2, loops: true, choices: [[], [1]]) {
            let input = InlineGraph<Int, SimpleEdge<Int>>(vertices: spec.vertices) { vertex in
                spec.arcs.filter { $0.source == vertex }.map(\.target)
            }
            let graph = try input.withTaskCancellation { $0 }
            let vertices = graph.filterVertices { $0.isMultiple(of: 2) }.vertices()
            try await check(vertices, count: spec.vertices.filter { $0.isMultiple(of: 2) }.count, context: "filter, \(spec.testDescription)")
            try await check(graph.lazy.shortestDistancesForAllPairs(repeating: .bfs()), count: spec.vertices.count, context: "rows, \(spec.testDescription)")

            for source in spec.vertices {
                let reachable = spec.hops(from: source).compactMap { $0 }.count
                let context = "from \(source), \(spec.testDescription)"
                try await check(graph.search(from: source, using: .bfs()), count: reachable, context: "BFS \(context)")
                try await check(graph.search(from: source, using: .dfs()), count: reachable, context: "DFS \(context)")
                #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                    try await check(graph.search(from: source, using: .dijkstra(weight: .unit)), count: reachable, context: "Dijkstra \(context)")
                #endif
            }
        }
    }

    private func check<S: Sequence>(_ values: S, count: Int, context: String) async throws {
        for prefix in 0 ... count {
            // Share one cursor across tasks even when the sequence has a value-type iterator.
            let iterator = AnyIterator(values.makeIterator())
            for _ in 0 ..< prefix {
                try #require(iterator.next() != nil, "\(context), prefix \(prefix)")
            }
            let stopped = await Task { @MainActor in
                withUnsafeCurrentTask { $0?.cancel() }
                return iterator.next() == nil
            }.value
            try #require(stopped, "\(context), yielded during cancellation after \(prefix)")
            try #require(iterator.next() == nil, "\(context), resumed after \(prefix)")
            try #require(Array(values).count == count, "\(context), fresh iterator after \(prefix)")
        }
    }
}

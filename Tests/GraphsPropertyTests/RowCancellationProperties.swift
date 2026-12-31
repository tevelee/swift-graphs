import Graphs
import Testing

struct RowCancellationProperties {
    @Test func onlyFinishedRowsPrecedeEachCancellation() async {
        let graphs = SmallGraphs.upTo(SmallGraphs.full ? 3 : 2, loops: true, choices: [[], [1]])
        for spec in graphs {
            // Each reachable vertex accounts for one BFS examination. A cancellation
            // on the final examination of a row still precedes its publication.
            var ends: [Int] = []
            for source in spec.vertices {
                let visits = spec.hops(from: source).compactMap { $0 }.count
                ends.append((ends.last ?? 0) + visits)
            }
            let total = ends.last ?? 0
            for limit in 0 ... total + 1 {
                let expected = ends.indices.filter { ends[$0] < limit }
                for paths in [false, true] {
                    let result = await run(spec, paths: paths, limit: limit)
                    if result.rows != expected || result.visits != min(limit, total) || result.cancelled != (limit <= total) {
                        Issue.record("Graph \(spec.testDescription), paths \(paths), limit \(limit), row ends \(ends), got \(result)")
                        return
                    }
                }
            }
        }
    }

    private func run(_ spec: GraphSpec, paths: Bool, limit: Int) async -> (rows: [Int], visits: Int, cancelled: Bool) {
        await Task {
            let graph = InlineGraph<Int, SimpleEdge<Int>>(vertices: spec.vertices) { vertex in
                spec.arcs.filter { $0.source == vertex }.map(\.target)
            }
            var rows: [Int] = []
            var visits = 0
            let examine: (Int) -> Void = { _ in
                visits += 1
                if visits == limit { withUnsafeCurrentTask { $0?.cancel() } }
            }
            do {
                try graph.withTaskCancellation { view in
                    if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                    if paths {
                        rows = view.lazy.shortestPathsForAllPairs(repeating: .bfs().observing(.vertexExamined, examine)).compactMap(\.source)
                    } else {
                        rows = view.lazy.shortestDistancesForAllPairs(repeating: .bfs().observing(.vertexExamined, examine)).map(\.source)
                    }
                }
                return (rows, visits, false)
            } catch {
                return (rows, visits, error is CancellationError)
            }
        }.value
    }
}

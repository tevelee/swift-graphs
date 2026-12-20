import Benchmark
import Graphs

func registerBreadthFirstGoalBenchmarks() {
    for copies in [1, 8] {
        let graph = Corridor(copies: copies)
        for observed in [false, true] {
            let mode = observed ? "observed" : "discovery"
            let name = "BFSGoals/\(mode)/copies-\(copies)"

            func measure<G: IncidenceGraph>(_ benchmark: Benchmark, _ input: G) where G.VertexDescriptor == Int {
                let target = graph.last
                var examinations = 0
                let distance: Int?
                benchmark.startMeasurement()
                if observed {
                    distance = input.shortestDistance(
                        from: 0,
                        to: target,
                        using: .bfs().observing(.vertexExamined) { _ in examinations += 1 }
                    )
                } else {
                    distance = input.shortestDistance(from: 0, to: target, using: .bfs())
                }
                benchmark.stopMeasurement()
                precondition(distance == target)
                precondition(examinations == (observed ? target + 1 : 0))
            }

            // Compare both forms inside a live task without requesting cancellation.
            Benchmark("\(name)/ordinary") { benchmark async in
                measure(benchmark, graph)
            }
            Benchmark("\(name)/cancellable") { benchmark async throws in
                try graph.withTaskCancellation { measure(benchmark, $0) }
            }
        }
    }
}

private struct Corridor: IncidenceGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let copies: Int
    let last = 4_000

    func outgoingEdges(of vertex: Int) -> Range<Int> {
        let start = vertex * copies
        return start ..< (vertex == last ? start : start + copies)
    }

    func source(of edge: Int) -> Int? { edge / copies }
    func destination(of edge: Int) -> Int? { edge / copies + 1 }
}

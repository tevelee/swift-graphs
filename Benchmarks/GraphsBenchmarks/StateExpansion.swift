import Benchmark
import Graphs

func registerStateExpansionBenchmarks() {
    let graph = ExpansionRow()
    for stride in [1, 8] {
        let name = "Expansion/4096/one-in-\(stride)"
        let expected = graph.edges.filter { $0.isMultiple(of: stride) }.reduce(0, +)

        func measure<G: IncidenceGraph>(
            _ benchmark: Benchmark,
            _ base: G,
            from source: G.VertexDescriptor,
            edgeID: @escaping (G.EdgeDescriptor) -> Int
        ) {
            let view = base.expanded(initialState: 0) { _, edge -> Int? in
                let id = edgeID(edge)
                return id.isMultiple(of: stride) ? id : nil
            }
            let row = view.outgoingEdges(of: view.start(at: source))
            var sum = 0
            benchmark.startMeasurement()
            for _ in 0 ..< 32 {
                for step in row { sum += step.destination.state }
            }
            benchmark.stopMeasurement()
            precondition(sum == expected * 32)
        }

        // Run every case in a task so opted-in views poll a live task.
        Benchmark("\(name)/ordinary") { benchmark async in
            measure(benchmark, graph, from: 0) { $0 }
        }
        Benchmark("\(name)/cancellable") { benchmark async throws in
            try graph.withTaskCancellation { measure(benchmark, $0, from: 0) { $0 } }
        }
        Benchmark("\(name)/memoized") { benchmark async throws in
            try graph.withTaskCancellation { measure(benchmark, $0.memoized(), from: 0) { $0 } }
        }
        Benchmark("\(name)/filtered") { benchmark async throws in
            try graph.withTaskCancellation { base in
                measure(benchmark, base.filterVertices { $0 >= 0 }, from: 0) { $0 }
            }
        }
        Benchmark("\(name)/nested") { benchmark async throws in
            try graph.withTaskCancellation { base in
                let first = base.expanded(initialState: 0) { state, _ in state + 1 }
                measure(benchmark, first, from: first.start(at: 0)) { $0.edge }
            }
        }
    }
}

private struct ExpansionRow: IncidenceGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let edges = Array(1 ... 4_096)
    func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? edges : [] }
    func source(of edge: Int) -> Int? { 0 }
    func destination(of edge: Int) -> Int? { edge }
}

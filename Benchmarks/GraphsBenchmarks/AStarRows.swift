import Benchmark
import Graphs

func registerAStarRowBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 2, maxDuration: .seconds(1), maxIterations: 25)
    for shape in RowShape.allCases {
        let name = "ShortestPath/AStar/rows/\(shape.rawValue)"
        // Both searches run in a task so the cancellable view polls a live task.
        Benchmark("\(name)/ordinary", configuration: configuration) { benchmark, graph async in
            shape.measure(benchmark, graph)
        } setup: {
            shape.graph()
        }
        Benchmark("\(name)/cancellable", configuration: configuration) { benchmark, graph async throws in
            try graph.withTaskCancellation { shape.measure(benchmark, $0) }
        } setup: {
            shape.graph()
        }
    }
}

private enum RowShape: String, CaseIterable {
    case chain, fan, dense

    var target: Int { self == .dense ? 192 : 4_096 }

    func graph() -> InlineGraph<Int, SimpleEdge<Int>> {
        var graph = InlineGraph<Int, SimpleEdge<Int>>()
        for vertex in 0 ... target { _ = graph.addVertex(vertex) }
        for vertex in 0 ..< target {
            _ = graph.addEdge(from: vertex, to: vertex + 1)
            switch self {
                case .chain: break
                case .fan:
                    if vertex > 1 { _ = graph.addEdge(from: 0, to: vertex) }
                case .dense:
                    for earlier in 0 ..< vertex { _ = graph.addEdge(from: vertex, to: earlier) }
            }
        }
        return graph
    }

    func measure<G: IncidenceGraph>(_ benchmark: Benchmark, _ graph: G) where G.VertexDescriptor == Int {
        let goal = target
        benchmark.startMeasurement()
        let path = graph.shortestPath(from: 0, to: goal, using: .aStar(weight: .uniform(UInt(1)), heuristic: .uniform(UInt.zero)))
        benchmark.stopMeasurement()
        let expected = self == .fan ? [0, goal - 1, goal] : Array(0 ... goal)
        precondition(path?.vertices == expected && path?.edges.count == expected.count - 1)
    }
}

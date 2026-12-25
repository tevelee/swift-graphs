import Benchmark
import Graphs

func registerBoundedDFSBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    let prefix = "Traversal/DFS/bounded"
    for limit: UInt in [1, 2, 10] {
        for observed in [false, true] {
            let mode = observed ? "observed" : "plain"
            Benchmark("\(prefix)/cross/\(limit)/\(mode)", configuration: configuration) { benchmark, input in
                let strategy = OrderedDepthFirstSearch<Graph>(order: .preorder).withinDepth(limit, revisiting: .whenShallower)
                var calls = 0
                let result: TraversalResult<Int, SimpleEdge<Int>>
                benchmark.startMeasurement()
                if observed {
                    result = input.graph.traverse(
                        from: 0,
                        using: strategy.observing { event in
                            if case .crossEdgeTraversed = event { calls += 1 }
                        }
                    )
                } else {
                    result = input.graph.traverse(from: 0, using: strategy)
                }
                benchmark.stopMeasurement()
                precondition(result.vertices == input.vertices && result.edges == input.edges)
                precondition(calls == (observed ? input.crossEdges : 0))
            } setup: {
                CrossEdges(width: 256)
            }
        }
    }

    for mode in ReopeningMode.allCases {
        for cancellable in [false, true] {
            let view = cancellable ? "cancellable" : "plain"
            Benchmark("\(prefix)/branches/\(mode)/\(view)", configuration: configuration) { benchmark, input async throws in
                if cancellable {
                    try input.graph.withTaskCancellation { input.measure(benchmark, on: $0, mode: mode) }
                } else {
                    input.measure(benchmark, on: input.graph, mode: mode)
                }
            } setup: {
                Branches(width: 2_048)
            }
        }
    }
}

private typealias Graph = InlineGraph<Int, SimpleEdge<Int>>

private struct CrossEdges {
    let graph: Graph
    let vertices: [Int]
    let edges: [SimpleEdge<Int>]
    let crossEdges: Int

    init(width: Int) {
        var input = Graph()
        for vertex in 0 ... width { _ = input.addVertex(vertex) }
        for child in 1 ... width {
            _ = input.addEdge(from: 0, to: child)
            // Each earlier sibling is finished when this child is expanded.
            for sibling in 1 ..< child { _ = input.addEdge(from: child, to: sibling) }
        }
        graph = input
        vertices = Array(0 ... width)
        edges = (1 ... width).map { SimpleEdge(source: 0, destination: $0) }
        crossEdges = width * (width - 1) / 2
    }
}

private enum ReopeningMode: CaseIterable {
    case eager, lazy, unboundedLazy
}

private struct Branches {
    let graph: Graph
    let bounded: [Int]
    let unbounded: [Int]
    let edges: [SimpleEdge<Int>]

    init(width: Int) {
        var input = Graph()
        for vertex in 0 ... 3 * width { _ = input.addVertex(vertex) }
        var tree: [SimpleEdge<Int>] = []
        func connect(_ source: Int, _ destination: Int) {
            _ = input.addEdge(from: source, to: destination)
            tree.append(SimpleEdge(source: source, destination: destination))
        }
        for child in 1 ... width {
            connect(0, child)
            connect(child, child + width)
        }
        // Shortcuts reopen the middle vertices, making their leaves reachable.
        for child in 1 ... width {
            connect(0, child + width)
            connect(child + width, child + 2 * width)
        }
        graph = input
        edges = tree
        bounded = [0] + (1 ... width).flatMap { [$0, $0 + width] } + Array((2 * width + 1) ... 3 * width)
        unbounded = [0] + (1 ... width).flatMap { [$0, $0 + width, $0 + 2 * width] }
    }

    func measure<G: IncidenceGraph>(_ benchmark: Benchmark, on input: G, mode: ReopeningMode)
    where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
        var strategy = OrderedDepthFirstSearch<G>(order: .preorder)
        if mode != .unboundedLazy { strategy = strategy.withinDepth(2, revisiting: .whenShallower) }
        benchmark.startMeasurement()
        if mode == .eager {
            let result = input.traverse(from: 0, using: strategy)
            benchmark.stopMeasurement()
            precondition(result.vertices == bounded && result.edges == edges)
        } else {
            let vertices = Array(input.search(from: 0, using: strategy))
            benchmark.stopMeasurement()
            precondition(vertices == (mode == .lazy ? bounded : unbounded))
        }
    }
}

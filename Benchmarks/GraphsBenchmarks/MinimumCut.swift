import Benchmark
import Graphs

private enum CutShape: String, CaseIterable {
    case isolates, path, star, cycle, complete, observedPath, bridgedCliques

    var count: Int {
        switch self {
            case .complete, .bridgedCliques: 96
            default: 160
        }
    }

    var expectedWeight: Int {
        switch self {
            case .isolates: 0
            case .path, .star, .observedPath: 1
            case .cycle: 2
            case .complete: count - 1
            case .bridgedCliques: 3
        }
    }

    func fixture() -> UndirectedGraphView<AdjacencyList> {
        var graph = AdjacencyList()
        let vertices = (0 ..< count).map { _ in graph.addVertex() }
        func connect(_ i: Int, _ j: Int) {
            graph.addEdge(from: vertices[i], to: vertices[j])
        }
        for i in vertices.indices {
            switch self {
                case .isolates: break
                case .path, .observedPath:
                    if i > 0 { connect(i - 1, i) }
                case .star:
                    if i > 0 { connect(0, i) }
                case .cycle: connect(i, (i + 1) % count)
                case .complete:
                    for j in 0 ..< i { connect(j, i) }
                case .bridgedCliques:
                    let first = i < count / 2 ? 0 : count / 2
                    for j in first ..< i { connect(j, i) }
            }
        }
        if self == .bridgedCliques {
            for _ in 0 ..< 3 { connect(count / 2 - 1, count / 2) }
        }
        return graph.undirected()
    }
}

func registerMinimumCutBenchmarks() {
    typealias Graph = UndirectedGraphView<AdjacencyList>
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for shape in CutShape.allCases {
        Benchmark("MinimumCut/StoerWagner/\(shape.rawValue)-\(shape.count)", configuration: configuration) { benchmark, graph in
            var events = 0
            let result: MinimumCutResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int>?
            benchmark.startMeasurement()
            if shape == .observedPath {
                result = graph.minimumCut(using: .stoerWagner(weight: .uniform(1)).observing { _ in events += 1 })
            } else {
                result = graph.minimumCut(weight: .uniform(1))
            }
            benchmark.stopMeasurement()

            guard let cut = result else { preconditionFailure("Missing minimum cut") }
            precondition(cut.cutWeight == shape.expectedWeight)
            precondition(!cut.partitionA.isEmpty && !cut.partitionB.isEmpty)
            precondition(cut.partitionA.isDisjoint(with: cut.partitionB))
            precondition(cut.partitionA.union(cut.partitionB) == Set(graph.vertices()))
            let crossing = graph.edges().filter { edge in
                cut.partitionA.contains(graph.source(of: edge)!) != cut.partitionA.contains(graph.destination(of: edge)!)
            }
            precondition(crossing.count == cut.cutWeight && crossing == cut.cutEdges)
            if shape == .observedPath {
                // Add every active vertex, start and finish each phase, merge once
                // per phase, and improve once because every path phase cuts one link.
                let n = shape.count
                precondition(events == n * (n + 1) / 2 - 1 + 3 * (n - 1) + 1)
            }
        } setup: {
            shape.fixture()
        }
    }

    // A directed cycle exercises edge listing before contraction. The
    // undirected views above start from symmetric outgoing rows instead.
    for count in [12, 90] {
        Benchmark("MinimumCut/StoerWagner/directedCycle-\(count)", configuration: configuration) { benchmark, graph in
            benchmark.startMeasurement()
            let cut = graph.minimumCut(weight: .uniform(1))
            benchmark.stopMeasurement()

            guard let cut else { preconditionFailure("Missing minimum cut") }
            precondition(cut.cutWeight == 2)
            let crossing = graph.edges().filter { cut.partitionA.contains($0.source) != cut.partitionA.contains($0.destination) }
            precondition(crossing.count == 2 && crossing == cut.cutEdges)
        } setup: { () -> InlineGraph<Int, SimpleEdge<Int>> in
            var graph = InlineGraph<Int, SimpleEdge<Int>>()
            for vertex in 0 ..< count { _ = graph.addVertex(vertex) }
            for vertex in 0 ..< count { _ = graph.addEdge(from: vertex, to: (vertex + 1) % count) }
            return graph
        }
    }
}

import Benchmark
import Graphs

private enum CommunityShape: String, CaseIterable {
    case isolates, path, hub, complete, parallelRing, cliques, weightedCliques, observedCliques

    var count: Int { self == .complete ? 320 : 4096 }

    var groupSize: Int {
        switch self {
            case .isolates: 1
            case .path, .parallelRing: 64
            case .hub, .complete: count
            case .cliques, .weightedCliques, .observedCliques: 8
        }
    }

    var modularity: Double {
        let groups = Double(count / groupSize)
        switch self {
            case .isolates, .hub, .complete: return 0
            case .parallelRing: return 1 - 1 / Double(groupSize) - 1 / groups
            case .cliques, .weightedCliques, .observedCliques: return 1 - 1 / groups
            case .path:
                // One link leaves each group for the next. The volume of a group counts two
                // per vertex, except at the ends of the path, and each link contributes two.
                let links = Double(count - 1)
                let volume = Double(2 * groupSize)
                let squares = 2 * (volume - 1) * (volume - 1) + (groups - 2) * volume * volume
                return (links - (groups - 1)) / links - squares / (4 * links * links)
        }
    }

    func fixture() -> (UndirectedGraphView<AdjacencyList>, [AdjacencyList.VertexDescriptor]) {
        var graph = AdjacencyList()
        let vertices = (0 ..< count).map { _ in graph.addVertex() }
        func connect(_ i: Int, _ j: Int) {
            graph.addEdge(from: vertices[i], to: vertices[j])
        }
        for i in vertices.indices {
            switch self {
                case .isolates: break
                case .path:
                    if i > 0 { connect(i - 1, i) }
                case .hub:
                    if i > 0 { connect(0, i) }
                case .parallelRing:
                    for _ in 0 ..< 8 { connect(i, (i + 1) % count) }
                case .complete, .cliques, .weightedCliques, .observedCliques:
                    let first = i / groupSize * groupSize
                    for j in first ..< i { connect(j, i) }
            }
        }
        return (graph.undirected(), vertices)
    }
}

func registerCommunityBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for shape in CommunityShape.allCases {
        Benchmark("Communities/Louvain/\(shape.rawValue)-\(shape.count)", configuration: configuration) { benchmark, fixture in
            let (graph, vertices) = fixture
            var moves = 0
            let result: CommunityDetectionResult<AdjacencyList.VertexDescriptor>
            benchmark.startMeasurement()
            switch shape {
                case .weightedCliques:
                    result = graph.communities(using: .louvain().weighted(by: .uniform(1)))
                case .observedCliques:
                    result = graph.communities(
                        using: .louvain().observing { event in
                            if case .vertexMoved = event { moves += 1 }
                        }
                    )
                default:
                    result = graph.communities()
            }
            benchmark.stopMeasurement()

            let size = shape.groupSize
            precondition(result.communityCount == vertices.count / size)
            precondition(abs(result.modularity - shape.modularity) < 1e-12)
            if shape == .observedCliques { precondition(moves == vertices.count - result.communityCount) }
            for (i, vertex) in vertices.enumerated() {
                precondition(result.communityIndex(for: vertex) == i / size)
                precondition(result.communities[i / size][i % size] == vertex)
            }
        } setup: {
            shape.fixture()
        }
    }
}

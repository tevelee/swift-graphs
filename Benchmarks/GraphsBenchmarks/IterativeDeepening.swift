import Benchmark
import Graphs

private enum DepthWorkload: String, CaseIterable {
    case chain, prefix, eager, observed, policy, retained, binaryTree, star

    var count: Int {
        switch self {
            case .binaryTree, .star: return 1_023
            default: return 200
        }
    }

    func graph() -> InlineGraph<Int, SimpleEdge<Int>> {
        var graph = InlineGraph<Int, SimpleEdge<Int>>()
        for vertex in 0 ..< count { _ = graph.addVertex(vertex) }
        for child in 1 ..< count {
            let parent: Int
            switch self {
                case .binaryTree: parent = (child - 1) / 2
                case .star: parent = 0
                default: parent = child - 1
            }
            _ = graph.addEdge(from: parent, to: child)
        }
        return graph
    }
}

func registerIterativeDeepeningBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for workload in DepthWorkload.allCases {
        Benchmark("Traversal/IDDFS/\(workload.rawValue)-\(workload.count)", configuration: configuration) { benchmark, graph in
            var calls = 0
            let vertices: [Int]
            benchmark.startMeasurement()
            switch workload {
                case .prefix:
                    vertices = graph.search(from: 0, using: .iterativelyDeepeningDFS()).prefix(10).map(\.currentVertex)
                case .eager:
                    vertices = graph.traverse(from: 0, using: .iterativelyDeepeningDFS()).vertices
                case .observed:
                    vertices = graph.search(from: 0, using: .iterativelyDeepeningDFS().observing(.vertexExamined) { _ in calls += 1 })
                        .map(\.currentVertex)
                case .policy:
                    let strategy = IterativelyDeepeningDepthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal { step in
                        calls += 1
                        return step.from < step.to
                    }
                    vertices = graph.search(from: 0, using: strategy).map(\.currentVertex)
                case .retained:
                    let results = Array(graph.search(from: 0, using: .iterativelyDeepeningDFS()))
                    benchmark.stopMeasurement()
                    precondition(results.count == workload.count)
                    for (index, result) in results.enumerated() {
                        precondition(result.currentVertex == index && result.depth() == index)
                        precondition(result.depth(of: index + 1) == nil)
                    }
                    return
                case .chain, .binaryTree, .star:
                    vertices = graph.search(from: 0, using: .iterativelyDeepeningDFS()).map(\.currentVertex)
            }
            benchmark.stopMeasurement()

            let count = workload == .prefix ? 10 : workload.count
            precondition(vertices.sorted() == Array(0 ..< count))
            // A chain pass of depth d examines d + 1 vertices and permits d tree edges.
            if workload == .observed { precondition(calls == count * (count + 1) / 2) }
            if workload == .policy { precondition(calls == count * (count - 1) / 2) }
        } setup: {
            workload.graph()
        }
    }

    Benchmark("Traversal/IDDFS/replay-200", configuration: configuration) { benchmark in
        let count = 200
        var opened: [Int] = []
        let graph = LazyIncidenceGraph(neighbors: { (vertex: Int) -> [Int] in
            opened.append(vertex)
            return vertex + 1 < count ? [vertex + 1] : []
        })
        benchmark.startMeasurement()
        let vertices = Array(graph.search(from: 0, using: .iterativelyDeepeningDFS()).map(\.currentVertex))
        benchmark.stopMeasurement()
        precondition(vertices == Array(0 ..< count) && opened == vertices)
    }
}

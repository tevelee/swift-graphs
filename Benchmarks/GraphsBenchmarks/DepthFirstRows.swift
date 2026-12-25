import Benchmark
import Graphs

private enum DFSWorkload: String, CaseIterable {
    case chain, postorder, tree, star, dense, parallel, budget, observed, policy
    case lazyCount, lazyChain, lazyDense

    var count: Int { self == .dense || self == .lazyDense ? 300 : 8_191 }
}

private struct DFSFixture {
    typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
    let graph: Graph
    let vertices: [Int]
    let edges: [SimpleEdge<Int>]

    init(_ workload: DFSWorkload) {
        let n = workload.count
        var rows = Array(repeating: [Int](), count: n)
        for child in 1 ..< n {
            switch workload {
                case .star: rows[0].append(child)
                case .tree: rows[(child - 1) / 2].append(child)
                case .parallel: rows[child - 1] = Array(repeating: child, count: 8)
                default: rows[child - 1].append(child)
            }
        }
        // Keep the chain successor first so even dense rows descend to the last vertex.
        if workload == .dense || workload == .lazyDense {
            for source in rows.indices { rows[source].append(contentsOf: 0 ..< n) }
        }
        var input = Graph()
        for vertex in rows.indices { _ = input.addVertex(vertex) }
        for source in rows.indices {
            for destination in rows[source] { _ = input.addEdge(from: source, to: destination) }
        }
        graph = input

        var order = Array(rows.indices)
        if workload == .tree {
            order.removeAll(keepingCapacity: true)
            func visit(_ vertex: Int) {
                order.append(vertex)
                for child in rows[vertex] { visit(child) }
            }
            visit(0)
        }
        if workload == .budget { order = Array(order.prefix(4_096)) }
        vertices = workload == .postorder ? Array(order.reversed()) : order
        // The last discovery exhausts the budget before its row opens.
        let opened = workload == .budget ? order.dropLast() : order[...]
        edges = opened.flatMap { source in
            rows[source].map { SimpleEdge(source: source, destination: $0) }
        }
    }
}

func registerDepthFirstRowBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for workload in DFSWorkload.allCases {
        Benchmark("Traversal/DFS/rows/\(workload.rawValue)-\(workload.count)", configuration: configuration) { benchmark, input in
            let graph = input.graph
            var calls = 0
            let result: TraversalResult<Int, SimpleEdge<Int>>
            benchmark.startMeasurement()
            switch workload {
                case .lazyCount:
                    var count = 0
                    for _ in DepthFirstSearchVisits(on: graph, from: 0) { count += 1 }
                    benchmark.stopMeasurement()
                    precondition(count == workload.count)
                    return
                case .lazyChain, .lazyDense:
                    var sum = 0
                    for visit in DepthFirstSearchVisits(on: graph, from: 0) { sum += visit.currentVertex }
                    benchmark.stopMeasurement()
                    precondition(sum == workload.count * (workload.count - 1) / 2)
                    return
                case .postorder:
                    result = graph.traverse(from: 0, using: .dfs(order: .postorder))
                case .budget:
                    result = graph.traverse(from: 0, using: .dfs().stoppingAfterDiscovering(4_096))
                case .observed:
                    result = graph.traverse(from: 0, using: .dfs().observing(.edgeExamined) { _ in calls += 1 })
                case .policy:
                    result = graph.traverse(
                        from: 0,
                        using: .dfs().allowingTraversal { step in
                            calls += 1
                            return step.from < step.to
                        }
                    )
                default:
                    result = graph.traverse(from: 0, using: .dfs())
            }
            benchmark.stopMeasurement()
            precondition(result.vertices == input.vertices && result.edges == input.edges)
            if workload == .observed || workload == .policy { precondition(calls == input.edges.count) }
        } setup: {
            DFSFixture(workload)
        }
    }
}

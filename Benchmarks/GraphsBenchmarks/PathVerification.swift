import Benchmark
import Graphs

func registerPathVerificationBenchmarks() {
    for count in [256, 4096] {
        let input = Route(count: count)
        let name = "PathVerification/ordered-\(count)"

        Benchmark("\(name)/direct") { benchmark async throws in
            benchmark.startMeasurement()
            try input.path.verify(in: input.graph)
            benchmark.stopMeasurement()
        }
        Benchmark("\(name)/cancellable") { benchmark async throws in
            try input.graph.withTaskCancellation { graph in
                benchmark.startMeasurement()
                try input.path.verify(in: graph)
                benchmark.stopMeasurement()
            }
        }
    }
}

private struct Route {
    typealias Vertex = OrderedVertexStorage.Vertex
    typealias Store = OrderedEdgeStorage<Vertex>

    let graph: AdjacencyListWithEdges<Store>
    let path: GraphPath<Vertex, Store.Edge>

    init(count: Int) {
        var graph = AdjacencyList.with(edges: Store())
        let start = graph.addVertex()
        var last = start
        var edges: [Store.Edge] = []
        for _ in 0 ..< count {
            let next = graph.addVertex()
            guard let edge = graph.addEdge(from: last, to: next) else { preconditionFailure("Missing step") }
            edges.append(edge)
            last = next
        }
        guard let path = GraphPath(from: start, edges: edges, in: graph) else { preconditionFailure("Invalid route") }
        self.graph = graph
        self.path = path
    }
}

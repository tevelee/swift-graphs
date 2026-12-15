import Benchmark
import Graphs

private typealias StorageGraph<Store: EdgeStorage> = StorageBackedAdjacencyList<
    OrderedVertexStorage,
    Store,
    DictionaryPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>,
    DictionaryPropertyMap<Store.Edge, EdgePropertyValues>
> where Store.Vertex == OrderedVertexStorage.Vertex

private enum StorageLabel: VertexProperty {
    static let defaultValue = 0
}

extension VertexProperties {
    fileprivate var storageLabel: Int {
        get { self[StorageLabel.self] }
        set { self[StorageLabel.self] = newValue }
    }
}

func registerStorageBenchmarks() {
    // Uncached Ordered scans all edges per incidence query. Keep a matched
    // small cohort for that control and the larger indexed workloads.
    for n in [1_000, 10_000] {
        var rng = SplitMix64(seed: 42)
        let edges = (0 ..< (n * 4)).compactMap { _ -> (Int, Int, Double)? in
            let source = rng.next(upperBound: n)
            let destination = rng.next(upperBound: n)
            guard source != destination else { return nil }
            return (source, destination, rng.nextDouble(in: 0.1 ... 100.0))
        }

        if n == 1_000 {
            registerStorage("Ordered-bare", n: n, edges: edges) { OrderedEdgeStorage() }
        }
        registerStorage("Ordered+CacheInOut", n: n, edges: edges) { OrderedEdgeStorage().cacheInOutEdges() }
        registerStorage("CSR-native", n: n, edges: edges) { CSREdgeStorage() }
        registerStorage("CSR+CacheInOut", n: n, edges: edges) { CSREdgeStorage().cacheInOutEdges() }
    }
}

private func registerStorage<Store: EdgeStorage & Sendable>(
    _ backend: String,
    n: Int,
    edges: [(Int, Int, Double)],
    makeStore: @escaping @Sendable () -> Store
) where Store.Vertex == OrderedVertexStorage.Vertex, Store.Edge: Sendable {
    let name = "\(backend)/\(n / 1_000)k-d8"

    @Sendable func build() -> (StorageGraph<Store>, BenchVertex) {
        var graph = StorageGraph(edgeStorage: makeStore())
        let vertices = (0 ..< n).map { _ in graph.addVertex() }
        for (source, destination, weight) in edges {
            graph.addEdge(from: vertices[source], to: vertices[destination]) { $0.weight = weight }
        }
        return (graph, vertices[0])
    }

    Benchmark("Storage/Dijkstra/\(name)") { benchmark in
        let (graph, source) = build()
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<StorageGraph<Store>, Nonnegative<Double>>.Result?
            for visit in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = visit
            }
            blackHole(last)
        }
        benchmark.stopMeasurement()
    }

    Benchmark("Storage/BFS/\(name)") { benchmark in
        let (graph, source) = build()
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var count = 0
            for _ in BreadthFirstSearch(on: graph, from: source) { count += 1 }
            blackHole(count)
        }
        benchmark.stopMeasurement()
    }

    Benchmark("Storage/Insert/\(name)") { benchmark in
        benchmark.startMeasurement()
        let (graph, _) = build()
        benchmark.stopMeasurement()
        precondition(graph.edgeCount == edges.count)
        blackHole(graph)
    }

    Benchmark("Storage/Bulk/\(name)") { benchmark in
        let input = edges.map { source, destination, weight in
            (source, destination, { (properties: inout EdgePropertyValues) in properties.weight = weight })
        }
        benchmark.startMeasurement()
        var graph = StorageGraph(edgeStorage: makeStore())
        graph.addEdges(providing: \.storageLabel, edges: input)
        benchmark.stopMeasurement()
        precondition(graph.edgeCount == edges.count)
        blackHole(graph)
    }
}

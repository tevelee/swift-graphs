import Benchmark
import Graphs

private enum StorageLabel: VertexProperty {
    static let defaultValue = 0
}

extension VertexProperties {
    fileprivate var storageLabel: Int {
        get { self[StorageLabel.self] }
        set { self[StorageLabel.self] = newValue }
    }
}

private enum StorageHistory: VertexProperty, EdgeProperty {
    static let defaultValue: [Int] = []
}

func registerStorageBenchmarks() {
    registerCSRTraversalBenchmarks()
    registerMatrixRemovalBenchmarks()
    registerMatrixQueryBenchmarks()

    // The same number of incident edges can touch one row or many.
    for neighbors in [1, 4_096] {
        for incoming in [false, true] {
            Benchmark("Storage/KeyedGraph/removeVertex/neighbors=\(neighbors),incoming=\(incoming)") { benchmark in
                var graph = KeyedGraph<Int, Void, Int>()
                for vertex in 0 ... neighbors { graph[vertex] = () }
                for value in 0 ..< 4_096 {
                    let neighbor = 1 + value % neighbors
                    graph.addEdge(from: incoming ? neighbor : 0, to: incoming ? 0 : neighbor, value: value)
                }
                benchmark.startMeasurement()
                graph.remove(vertex: 0)
                benchmark.stopMeasurement()
                precondition(graph.vertexCount == neighbors && graph.edgeCount == 0)
                precondition(graph.inDegree(of: 1) == 0 && graph.outDegree(of: 1) == 0)
                blackHole(graph)
            }
        }
    }

    registerKeyedEdgeRemovalBenchmarks()

    // Hold the edge count fixed to isolate the cost of indexing distinct labels.
    for labels in [64, 65_536] {
        Benchmark("Storage/InlineGraph/pairs/labels=\(labels),edges=65536") { benchmark, input in
            benchmark.startMeasurement()
            let graph = InlineGraph(edges: input)
            benchmark.stopMeasurement()
            precondition(graph.vertexCount == labels && graph.edgeCount == input.count)
            blackHole(graph)
        } setup: {
            (0 ..< 65_536).map { (source: $0 % labels, destination: ($0 + 1) % labels) }
        }

        Benchmark("Storage/BulkLabels/COO/labels=\(labels),edges=65536") { benchmark, input in
            var graph = AdjacencyListWithEdges(edgeStorage: COOEdgeStorage())
            benchmark.startMeasurement()
            graph.addEdges(providing: \.storageLabel, edges: input)
            benchmark.stopMeasurement()
            precondition(graph.vertexCount == labels && graph.edgeCount == input.count)
            blackHole(graph)
        } setup: {
            (0 ..< 65_536).map { (source: $0 % labels, destination: ($0 + 1) % labels) }
        }
    }

    // Compare unique sources, repeated sources and rows that append new sinks.
    for distinct in [32, 32_768] {
        for sinks in [false, true] {
            Benchmark("Storage/InlineGraph/neighbors/sources=\(distinct),sinks=\(sinks)") { benchmark, input in
                benchmark.startMeasurement()
                let graph = InlineGraph(vertices: input) { source in
                    [sinks ? distinct + source : (source + 1) % distinct]
                }
                benchmark.stopMeasurement()
                precondition(graph.vertexCount == (sinks ? 2 * distinct : distinct) && graph.edgeCount == distinct)
                blackHole(graph)
            } setup: {
                (0 ..< 32_768).map { $0 % distinct }
            }
        }
    }

    registerIncidenceBenchmarks()

    // Build fresh storage outside the measurement so each removal owns its rows.
    let size = 32_768
    for present in [true, false] {
        Benchmark("Storage/InlineGraph/removeVertex/present=\(present)") { benchmark in
            var graph = InlineGraph(vertices: 0 ..< size) { [($0 + 1) % size] }
            benchmark.startMeasurement()
            graph.remove(vertex: present ? size - 1 : size)
            benchmark.stopMeasurement()
            precondition(graph.vertexCount == (present ? size - 1 : size))
            precondition(graph.edgeCount == (present ? size - 2 : size))
            blackHole(graph)
        }
    }

    for distinct in [1, 32_768] {
        Benchmark("Storage/InlineGraph/removeEdge/destinations=\(distinct)") { benchmark in
            var graph = InlineGraph(vertices: [0]) { _ in (0 ..< size).map { $0 % distinct } }
            let edge = SimpleEdge(source: 0, destination: distinct / 2)
            benchmark.startMeasurement()
            graph.remove(edge: edge)
            benchmark.stopMeasurement()
            precondition(graph.outDegree(of: 0) == size - size / distinct)
            blackHole(graph)
        }
    }

    for count in [1_024, 8_192] {
        Benchmark("Storage/BipartiteAdjacencyList/appendProperties/count=\(count)") { benchmark in
            var graph = BipartiteAdjacencyList()
            let left = graph.addVertex(to: .left)
            let right = graph.addVertex(to: .right)
            let edge = graph.addEdge(from: left, to: right)!
            benchmark.startMeasurement()
            for index in 0 ..< count {
                graph[left][StorageHistory.self].append(index)
                graph[edge][StorageHistory.self].append(-index)
            }
            benchmark.stopMeasurement()
            precondition(graph[left][StorageHistory.self].count == count)
            precondition(graph[edge][StorageHistory.self].count == count)
            blackHole(graph)
        }
    }

    // Group predecessor vertices by destination.
    for destinations in [1, 256] {
        Benchmark("PropertyMap/Predecessors/rows-\(destinations)") { benchmark in
            var rows = DictionaryPropertyMap<Int, [Int]>(defaultValue: [])
            benchmark.startMeasurement()
            for source in 0 ..< 8_192 {
                rows[source % destinations].append(source)
            }
            benchmark.stopMeasurement()
            for destination in 0 ..< destinations {
                precondition(rows[destination].elementsEqual(stride(from: destination, to: 8_192, by: destinations)))
            }
        }
    }

    for count in [1_024, 8_192] {
        Benchmark("Storage/KeyedGraph/appendEdgeValue/count=\(count)") { benchmark in
            var graph = KeyedGraph<Int, Void, [Int]>()
            graph[0] = ()
            let edge = graph.addEdge(from: 0, to: 0, value: [])!
            benchmark.startMeasurement()
            for index in 0 ..< count { graph[edge].append(index) }
            benchmark.stopMeasurement()
            precondition(graph[edge].count == count)
            blackHole(graph)
        }
    }

    // Keep the number of writes fixed while varying how often keys repeat.
    for count in [32, 32_768] {
        Benchmark("Storage/KeyedGraph/setVertex/keys=\(count)") { benchmark, keys in
            var graph = KeyedGraph<String, Int, Int>()
            benchmark.startMeasurement()
            for (index, key) in keys.enumerated() { graph[key] = index }
            benchmark.stopMeasurement()
            precondition(graph.vertexCount == count && graph[keys[0]] == keys.count - count)
            blackHole(graph)
        } setup: {
            (0 ..< 32_768).map { "station-\($0 % count)" }
        }

        Benchmark("Storage/KeyedGraph/addEdge/keys=\(count)") { benchmark, keys in
            var graph = KeyedGraph<String, Int, Int>()
            for key in keys.prefix(count) { graph[key] = 0 }
            benchmark.startMeasurement()
            for index in keys.indices {
                graph.addEdge(from: keys[index], to: keys[(index + 1) % count], value: index)
            }
            benchmark.stopMeasurement()
            precondition(graph.edgeCount == keys.count && graph.inDegree(of: keys[0]) == keys.count / count)
            blackHole(graph)
        } setup: {
            (0 ..< 32_768).map { "station-\($0 % count)" }
        }
    }
}

private func registerMatrixQueryBenchmarks() {
    let size = 128
    for degree in [2, size / 2, size] {
        let makeGraph: @Sendable () -> AdjacencyMatrix = {
            var graph = AdjacencyMatrix()
            let vertices = (0 ..< size).map { _ in graph.addVertex() }
            for i in vertices.indices {
                for offset in (0 ..< degree).reversed() {
                    graph.addEdge(from: vertices[i], to: vertices[(i + offset) % size])
                }
            }
            return graph
        }
        let name = "Storage/AdjacencyMatrix/queries/degree=\(degree)"
        Benchmark("\(name)/degrees") { benchmark, graph in
            var total = 0
            benchmark.startMeasurement()
            for vertex in graph.vertices() {
                total += graph.outDegree(of: vertex) + graph.inDegree(of: vertex)
            }
            benchmark.stopMeasurement()
            precondition(total == 2 * graph.edgeCount)
        } setup: {
            makeGraph()
        }

        Benchmark("\(name)/incidences") { benchmark, graph in
            benchmark.startMeasurement()
            for vertex in graph.vertices() {
                blackHole(graph.outgoingEdges(of: vertex))
                blackHole(graph.incomingEdges(of: vertex))
            }
            benchmark.stopMeasurement()
        } setup: {
            makeGraph()
        }

        Benchmark("\(name)/neighbors") { benchmark, graph in
            benchmark.startMeasurement()
            for vertex in graph.vertices() { blackHole(graph.adjacentVertices(of: vertex)) }
            benchmark.stopMeasurement()
        } setup: {
            makeGraph()
        }
    }
}

private func registerMatrixRemovalBenchmarks() {
    // Doubling the dimension quadruples the edge count in a full matrix.
    for size in [32, 64, 128] {
        Benchmark("Storage/AdjacencyMatrix/removeVertex/size=\(size)") { benchmark in
            var graph = AdjacencyMatrix()
            let vertices = (0 ..< size).map { _ in graph.addVertex() }
            for source in vertices {
                for destination in vertices { graph.addEdge(from: source, to: destination) }
            }
            benchmark.startMeasurement()
            graph.remove(vertex: vertices[size / 2])
            benchmark.stopMeasurement()
            precondition(graph.vertexCount == size - 1 && graph.edgeCount == (size - 1) * (size - 1))
            blackHole(graph)
        }
    }
}

private func registerIncidenceBenchmarks() {
    // Uncached Ordered scans all edges per incidence query. Keep a matched
    // small cohort for that control and the larger indexed workloads.
    for n in [1_000, 10_000] {
        if n == 1_000 {
            registerStorage("Ordered-bare", n: n) { OrderedEdgeStorage() }
        }
        registerStorage("Ordered+CacheInOut", n: n) { IndexedOrderedEdgeStorage() }
        registerStorage("CSR-native", n: n) { CSREdgeStorage() }
        registerStorage("CSR+CacheInOut", n: n) { CSREdgeStorage().cacheInOutEdges() }
    }

    Benchmark("Storage/CacheInOutEdges/binary/parents=8192") { (benchmark: Benchmark, store: BinaryEdgeStore<Int>) in
        benchmark.startMeasurement()
        let cached = store.cacheInOutEdges()
        benchmark.stopMeasurement()
        precondition(cached.outDegree(of: 1) == 2)
        blackHole(cached)
    } setup: {
        var store = BinaryEdgeStore<Int>()
        for parent in 0 ..< 8_192 {
            _ = store.setChild(of: parent, at: .right, to: 2 * parent + 2)
            store.addEdge(from: parent, to: 2 * parent + 1)
        }
        return store
    }

    // Remove loops in reverse order before timing retirement in vertex insertion order.
    for count in [1_024, 8_192] {
        Benchmark("Storage/CacheInOutEdges/retireIsolated/count=\(count)") { benchmark in
            var store = IndexedOrderedEdgeStorage<Int>()
            let loops = (0 ..< count).map { store.addEdge(from: $0, to: $0) }
            for edge in loops.reversed() { store.remove(edge: edge) }
            benchmark.startMeasurement()
            for vertex in 0 ..< count { store.removeIsolatedVertex(vertex) }
            benchmark.stopMeasurement()
            blackHole(store)
        }
    }
}

private func registerStorage<Store: EdgeStorage & Sendable>(
    _ backend: String,
    n: Int,
    makeStore: @escaping @Sendable () -> Store
) where Store.Vertex == OrderedVertexStorage.Vertex, Store.Edge: Sendable {
    let name = "\(backend)/n=\(n),d=8"

    func makeEdges() -> [(Int, Int, Double)] {
        var rng = SplitMix64(seed: 42)
        return (0 ..< (n * 4)).compactMap { _ -> (Int, Int, Double)? in
            let source = rng.next(upperBound: n)
            let destination = rng.next(upperBound: n)
            guard source != destination else { return nil }
            return (source, destination, rng.nextDouble(in: 0.1 ... 100.0))
        }
    }

    func build(_ edges: [(Int, Int, Double)]) -> (AdjacencyListWithEdges<Store>, BenchVertex) {
        var graph = AdjacencyListWithEdges(edgeStorage: makeStore())
        let vertices = (0 ..< n).map { _ in graph.addVertex() }
        for (source, destination, weight) in edges {
            graph.addEdge(from: vertices[source], to: vertices[destination]) { $0.weight = weight }
        }
        return (graph, vertices[0])
    }

    Benchmark("Storage/Dijkstra/\(name)") { benchmark, fixture in
        let (graph, source) = fixture
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<AdjacencyListWithEdges<Store>, Nonnegative<Double>>.Result?
            for visit in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = visit
            }
            blackHole(last)
        }
        benchmark.stopMeasurement()
    } setup: {
        build(makeEdges())
    }

    Benchmark("Storage/BFS/\(name)") { benchmark, fixture in
        let (graph, source) = fixture
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var count = 0
            for _ in BreadthFirstSearch(on: graph, from: source) { count += 1 }
            blackHole(count)
        }
        benchmark.stopMeasurement()
    } setup: {
        build(makeEdges())
    }

    Benchmark("Storage/Insert/\(name)") { benchmark, edges in
        benchmark.startMeasurement()
        let (graph, _) = build(edges)
        benchmark.stopMeasurement()
        precondition(graph.edgeCount == edges.count)
        blackHole(graph)
    } setup: {
        makeEdges()
    }

    Benchmark("Storage/Bulk/\(name)") { benchmark, edges in
        let input = edges.map { source, destination, weight in
            (source, destination, { (properties: inout EdgePropertyValues) in properties.weight = weight })
        }
        benchmark.startMeasurement()
        var graph = AdjacencyListWithEdges(edgeStorage: makeStore())
        graph.addEdges(providing: \.storageLabel, edges: input)
        benchmark.stopMeasurement()
        precondition(graph.edgeCount == edges.count)
        blackHole(graph)
    } setup: {
        makeEdges()
    }
}

private func registerCSRTraversalBenchmarks() {
    for degree in [1, 8, 32] {
        let count = 4_096
        var graph = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage<OrderedVertexStorage.Vertex>())
        let vertices = (0 ..< count).map { _ in graph.addVertex() }
        for i in vertices.indices {
            for step in 0 ..< degree {
                graph.addEdge(from: vertices[i], to: vertices[(i + 1 + step * 37) % count])
            }
        }
        let routes = graph
        let start = vertices[0]
        Benchmark("Storage/CSR/distances/degree-\(degree)") { _ in
            blackHole(routes.unweightedDistances(from: start))
        }
        Benchmark("Storage/CSR/reachability/degree-\(degree)") { _ in
            blackHole(routes.reachableVertices(from: start))
        }
    }
}

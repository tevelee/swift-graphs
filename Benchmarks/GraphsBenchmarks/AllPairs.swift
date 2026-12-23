import Benchmark
import Graphs

func registerAllPairsBenchmarks() {
    registerSnapshotRows()
    registerRepeatedBFSTables()
    registerAllPairsCancellationBenchmarks()
    registerAllPairsShapes()

    // Floyd-Warshall is O(V³); keep V modest.
    Benchmark("AllPairs/FloydWarshall/dense-200") { benchmark in
        let (graph, _) = makeSparseGraph(n: 200, avgDegree: 20)
        let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
            blackHole(result)
        }
    }

    // Johnson is O(V·E·log V) on sparse graphs — better than Floyd-Warshall once V is large.
    Benchmark("AllPairs/Johnson/sparse-500-d8") { benchmark in
        let (graph, _) = makeSparseGraph(n: 500, avgDegree: 8)
        let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
            blackHole(result)
        }
    }

    // Cores that share storage slow each other down without changing the table. Compare these with one core.
    for cores in [1, 4] {
        Benchmark("AllPairs/Johnson/sparse-1k-d8-cores-\(cores)") { benchmark in
            let (graph, _) = makeSparseGraph(n: 1_000, avgDegree: 8)
            let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                blackHole(graph.shortestPathsForAllPairs(using: .johnson(weight: weight).multicore(limit: cores)))
            }
        }
    }
}

private func registerSnapshotRows() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for width in [1, 8] {
        @Sendable func snapshot(_ count: Int) -> IncidenceSnapshot<Int, SimpleEdge<Int>> {
            InlineGraph(vertices: Array(0 ..< count)) { vertex in
                Array((vertex + 1) ..< min(vertex + 1 + width, count))
            }.snapshot()
        }

        Benchmark("SnapshotRows/BFSFirst/2048-d\(width)", configuration: configuration) { benchmark, graph in
            benchmark.startMeasurement()
            var rows = graph.distanceRows(using: .bfs()).makeIterator()
            let first = rows.next()
            benchmark.stopMeasurement()
            precondition(first?.distances.count == 2048)
        } setup: {
            snapshot(2048)
        }

        Benchmark("SnapshotRows/BFSFirstFiltered/2048-d\(width)", configuration: configuration) { benchmark, graph in
            // The same reachable pairs as BFSFirst, through a lazy row.
            let filtered = graph.filterEdges { $0.destination > $0.source }
            benchmark.startMeasurement()
            var rows = filtered.distanceRows(using: .bfs()).makeIterator()
            let first = rows.next()
            benchmark.stopMeasurement()
            precondition(first?.distances.count == 2048)
        } setup: {
            snapshot(2048)
        }

        let expected = 96 * 97 / 2
        Benchmark("SnapshotRows/BFS/96-d\(width)", configuration: configuration) { benchmark, graph in
            benchmark.startMeasurement()
            let count = graph.distanceRows(using: .bfs()).reduce(0) { $0 + $1.distances.count }
            benchmark.stopMeasurement()
            precondition(count == expected)
        } setup: {
            snapshot(96)
        }
        Benchmark("SnapshotRows/Dijkstra/96-d\(width)", configuration: configuration) { benchmark, graph in
            benchmark.startMeasurement()
            let count = graph.distanceRows(using: .dijkstra(weight: .uniform(UInt(1)))).reduce(0) { $0 + $1.distances.count }
            benchmark.stopMeasurement()
            precondition(count == expected)
        } setup: {
            snapshot(96)
        }
        Benchmark("SnapshotRows/DAG/96-d\(width)", configuration: configuration) { benchmark, dag in
            benchmark.startMeasurement()
            let count = dag.distanceRows(using: .dag(weight: .uniform(-1))).reduce(0) { $0 + $1.distances.count }
            benchmark.stopMeasurement()
            precondition(count == expected)
        } setup: {
            snapshot(96).acyclicView()!
        }
    }
}

private enum AllPairsMethod: String, CaseIterable {
    case floydWarshall = "FloydWarshall"
    case johnson = "Johnson"
}

private func registerAllPairsCancellationBenchmarks() {
    let count = 128
    let width = 8
    let graph = InlineGraph(vertices: Array(0 ..< count)) { vertex in
        (1 ... width).map { (vertex + $0) % count }
    }
    for method in AllPairsMethod.allCases {
        let name = "AllPairs/Cancellation/\(method.rawValue)/\(count)-d\(width)"
        Benchmark("\(name)/ordinary") { benchmark async in
            measure(benchmark, graph, method, count: count, width: width)
        }
        Benchmark("\(name)/cancellable") { benchmark async throws in
            try graph.withTaskCancellation { view in
                measure(benchmark, view, method, count: count, width: width)
            }
        }
    }
}

private func measure<G: IncidenceGraph & VertexListGraph>(
    _ benchmark: Benchmark,
    _ graph: G,
    _ method: AllPairsMethod,
    count: Int,
    width: Int
) where G.VertexDescriptor == Int {
    let table = measureTable(benchmark, graph, method, weight: .uniform(1))

    // Each unit-cost edge advances at most width positions around the ring.
    for source in 0 ..< count {
        for target in 0 ..< count {
            let steps = (target - source + count) % count
            let expected = (steps + width - 1) / width
            precondition(table.distance(from: source, to: target) == .finite(Double(expected)))
        }
    }
}

private func measureTable<G: IncidenceGraph & VertexListGraph>(
    _ benchmark: Benchmark,
    _ graph: G,
    _ method: AllPairsMethod,
    weight: CostDefinition<G, Double>
) -> AllPairsShortestPaths<G.VertexDescriptor, G.EdgeDescriptor, Double> where G.VertexDescriptor: Hashable {
    let table: AllPairsShortestPaths<G.VertexDescriptor, G.EdgeDescriptor, Double>
    benchmark.startMeasurement()
    switch method {
        case .floydWarshall:
            table = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
        case .johnson:
            table = graph.shortestPathsForAllPairs(using: .johnson(weight: weight))
    }
    benchmark.stopMeasurement()
    return table
}

private enum TableShape: String, CaseIterable {
    case forward, reverse, cycles, edgeless, complete, parallel

    func distance(from i: Int, to j: Int) -> Int? {
        switch self {
            case .forward, .parallel: j >= i ? j - i : nil
            case .reverse: i >= j ? i - j : nil
            case .cycles: i / 8 == j / 8 ? (j - i + 8) % 8 : nil
            case .edgeless: i == j ? 0 : nil
            case .complete: i == j ? 0 : 1
        }
    }

    func fixture() -> (AdjacencyList, [AdjacencyList.VertexDescriptor]) {
        var graph = AdjacencyList()
        let count = self == .complete ? 96 : 224
        let vertices = (0 ..< count).map { _ in graph.addVertex() }
        for (i, source) in vertices.enumerated() {
            switch self {
                case .forward, .parallel:
                    guard i + 1 < count else { continue }
                    // Offer the cheapest edge last, leaving stale heap entries in Johnson.
                    for cost in (1 ... (self == .parallel ? 8 : 1)).reversed() {
                        graph.addEdge(from: source, to: vertices[i + 1]) { $0.weight = Double(cost) }
                    }
                case .reverse:
                    if i > 0 { graph.addEdge(from: source, to: vertices[i - 1]) }
                case .cycles:
                    graph.addEdge(from: source, to: vertices[i / 8 * 8 + (i + 1) % 8])
                case .edgeless: break
                case .complete:
                    for target in vertices where target != source {
                        graph.addEdge(from: source, to: target)
                    }
            }
        }
        return (graph, vertices)
    }
}

private func registerAllPairsShapes() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for shape in TableShape.allCases {
        for method in AllPairsMethod.allCases {
            Benchmark("AllPairs/Shape/\(method.rawValue)/\(shape.rawValue)", configuration: configuration) { benchmark, fixture in
                let (graph, vertices) = fixture
                let weight: CostDefinition<AdjacencyList, Double> = shape == .parallel ? .property(\.weight) : .uniform(1)
                let table = measureTable(benchmark, graph, method, weight: weight)
                for (i, source) in vertices.enumerated() {
                    let row = table.predecessors[source]!
                    for (j, target) in vertices.enumerated() {
                        let steps = shape.distance(from: i, to: j)
                        let expected = steps.map { Cost.finite(Double($0)) } ?? .infinite
                        precondition(table.distance(from: source, to: target) == expected)
                        let edge = row[target, default: nil]
                        if let steps, steps > 0 {
                            guard let edge, let previous = graph.source(of: edge) else {
                                preconditionFailure("Missing predecessor")
                            }
                            precondition(graph.destination(of: edge) == target)
                            precondition(table.distance(from: source, to: previous) == .finite(Double(steps - 1)))
                            if shape == .parallel { precondition(graph[edge].weight == 1) }
                        } else {
                            precondition(edge == nil)
                        }
                    }
                }
            } setup: {
                shape.fixture()
            }
        }
    }
}

private func registerRepeatedBFSTables() {
    // Keep both vertex and edge counts fixed. Only the size of each reachable row changes.
    let count = 128
    for size in [1, 8, count] {
        let graph = InlineGraph(vertices: Array(0 ..< count)) { vertex in
            [vertex / size * size + (vertex + 1) % size]
        }
        let name = "AllPairs/RepeatedBFS/\(count)-cycle-\(size)"
        Benchmark(name) { benchmark in
            benchmark.startMeasurement()
            let table = graph.shortestPathsForAllPairs(using: .bfs().allPairs())
            benchmark.stopMeasurement()

            for source in 0 ..< count {
                for target in 0 ..< count {
                    let sameCycle = source / size == target / size
                    let hops = (target - source + size) % size
                    let expected: Cost<Int> = sameCycle ? .finite(hops) : .infinite
                    precondition(table.distance(from: source, to: target) == expected)
                }
                let last = source / size * size + (source + size - 1) % size
                precondition(table.path(from: source, to: last, in: graph)?.edges.count == size - 1)
            }
        }
    }
}

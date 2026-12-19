import Benchmark
import Graphs

func registerAllPairsBenchmarks() {
    registerSnapshotRows()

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

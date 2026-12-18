import Benchmark
import Graphs

func registerShortestPathBenchmarks() {
    // MARK: Dijkstra

    Benchmark("ShortestPath/Dijkstra/sparse-1k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 1_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<BenchGraph, Nonnegative<Double>>.Result?
            for r in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = r
            }
            blackHole(last)
        }
    }

    Benchmark("ShortestPath/Dijkstra/sparse-10k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<BenchGraph, Nonnegative<Double>>.Result?
            for r in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = r
            }
            blackHole(last)
        }
    }

    Benchmark("ShortestPath/Dijkstra/dense-500-d50") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 500, avgDegree: 50)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            var last: Dijkstra<BenchGraph, Nonnegative<Double>>.Result?
            for r in Dijkstra(on: graph, from: source, edgeWeight: .nonnegative(.property(\.weight))) {
                last = r
            }
            blackHole(last)
        }
    }

    // MARK: Single-pair Dijkstra (via the high-level facade)

    Benchmark("ShortestPath/Dijkstra/single-pair-10k") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        let target = vertices[vertices.count - 1]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let path = graph.shortestPath(from: source, to: target, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
            blackHole(path)
        }
    }

    // MARK: IDA*

    // A zero heuristic gives one contour for zero-cost edges and one per
    // distance threshold for unit costs. Both chains have a unique route.
    for (length, cost) in [(128, UInt(0)), (32, UInt(1))] {
        let contours = cost == 0 ? 1 : length + 1
        let name = "ShortestPath/IDAStar/chain-\(length)-contours-\(contours)"
        let graph = InlineGraph(edges: (0 ..< length).map { ($0, $0 + 1) })

        Benchmark("\(name)/plain") { benchmark in
            let path = graph.shortestPath(from: 0, to: length, using: .idaStar(weight: .uniform(cost), heuristic: .uniform(0)))
            benchmark.stopMeasurement()
            precondition(path?.vertices == Array(0 ... length) && path?.edges.count == length)
        }

        Benchmark("\(name)/cancellable") { benchmark in
            let path = try? graph.withTaskCancellation { view in
                view.shortestPath(from: 0, to: length, using: .idaStar(weight: .uniform(cost), heuristic: .uniform(0)))
            }
            benchmark.stopMeasurement()
            precondition(path?.vertices == Array(0 ... length) && path?.edges.count == length)
        }
    }

    // MARK: Bidirectional Dijkstra

    Benchmark("ShortestPath/BidirectionalDijkstra/sparse-10k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
        let source = vertices[0]
        let target = vertices[vertices.count - 1]
        let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
        let algorithm: BidirectionalDijkstraShortestPath<BenchGraph, Nonnegative<Double>> = .bidirectionalDijkstra(weight: .nonnegative(weight))
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let path = graph.shortestPath(from: source, to: target, using: algorithm)
            blackHole(path)
        }
    }

    // MARK: Bellman-Ford (O(V·E) — keep small)

    Benchmark("ShortestPath/BellmanFord/sparse-500-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 500, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.shortestPaths(
                from: source,
                using: .bellmanFord(weight: .property(\.weight))
            )
            blackHole(result)
        }
    }

    Benchmark("ShortestPath/BellmanFord/single-pair-500") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 500, avgDegree: 8)
        let search = BellmanFord(on: graph, edgeWeight: .property(\.weight))
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(search.shortestPath(from: vertices[0], to: vertices[499]))
        }
    }

    // MARK: SPFA

    Benchmark("ShortestPath/SPFA/sparse-1k-d8") { benchmark in
        let (graph, vertices) = makeSparseGraph(n: 1_000, avgDegree: 8)
        let source = vertices[0]
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.shortestPaths(from: source, using: .spfa(weight: .property(\.weight)))
            blackHole(result)
        }
    }
}

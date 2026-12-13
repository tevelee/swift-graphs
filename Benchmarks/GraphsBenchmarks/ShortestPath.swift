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

    // Same 500-edge path, with and without reusing the search and reconstruction.
    Benchmark("ShortestPath/Dijkstra/repeated-chain-500/search") { benchmark in
        let graph = InlineGraph<Int, SimpleEdge<Int>>(edges: (0 ..< 500).map { ($0, $0 + 1) })
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.shortestPaths(from: 0, using: .dijkstra(weight: .uniform(UInt(1))))
            blackHole(result.path(to: 500, in: graph))
        }
    }

    Benchmark("ShortestPath/Dijkstra/repeated-chain-500/reconstruct") { benchmark in
        let graph = InlineGraph<Int, SimpleEdge<Int>>(edges: (0 ..< 500).map { ($0, $0 + 1) })
        let result = graph.shortestPaths(from: 0, using: .dijkstra(weight: .uniform(UInt(1))))
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(result.path(to: 500, in: graph))
        }
    }

    Benchmark("ShortestPath/Dijkstra/repeated-chain-500/memoized") { benchmark in
        let graph = InlineGraph<Int, SimpleEdge<Int>>(edges: (0 ..< 500).map { ($0, $0 + 1) })
        let routes = graph.memoizedShortestPaths(using: .dijkstra(weight: .uniform(UInt(1))))
        blackHole(routes.path(from: 0, to: 500))
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(routes.path(from: 0, to: 500))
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

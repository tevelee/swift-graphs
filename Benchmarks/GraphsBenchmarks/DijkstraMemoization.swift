import Benchmark
import Graphs

func registerDijkstraMemoizationBenchmarks() {
    Benchmark("ShortestPath/DijkstraMemoization/uncached-sparse-1k-d8") { benchmark, queries in
        queries.measure(benchmark, using: queries.paths)
    } setup: {
        DijkstraQueries()
    }

    Benchmark("ShortestPath/DijkstraMemoization/cold-sparse-1k-d8") { benchmark, queries in
        queries.measure(benchmark, using: queries.paths.memoized())
    } setup: {
        DijkstraQueries()
    }

    Benchmark("ShortestPath/DijkstraMemoization/warm-sparse-1k-d8") { benchmark, fixture in
        let (queries, cache): (DijkstraQueries, MemoizedPropertyMap<DijkstraPaths>) = fixture
        queries.measure(benchmark, using: cache)
    } setup: {
        let queries = DijkstraQueries()
        let cache = queries.paths.memoized()
        for source in queries.sources {
            blackHole(cache[source])
        }
        return (queries, cache)
    }

    Benchmark("ShortestPath/DijkstraMemoization/lru-1-sparse-1k-d8") { benchmark, queries in
        queries.measure(benchmark, using: queries.paths.memoized(capacity: 1))
    } setup: {
        DijkstraQueries()
    }
}

private struct DijkstraPaths: PropertyMap {
    let graph: BenchGraph

    subscript(source: BenchVertex) -> SingleSourceShortestPaths<BenchVertex, BenchGraph.EdgeDescriptor, Double> {
        graph.shortestPaths(from: source, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
    }
}

private struct DijkstraQueries {
    let paths: DijkstraPaths
    let sources: [BenchVertex]
    let targets: [BenchVertex]

    init() {
        let (graph, vertices) = makeSparseGraph(n: 1_000, avgDegree: 8)
        paths = DijkstraPaths(graph: graph)
        sources = Array(vertices.prefix(2))
        targets = Array(vertices[995 ... 998])  // Both sources can reach all four destinations in this fixture.
    }

    // One sample alternates sources for each destination. Keep cache creation and teardown outside the timer.
    func measure(_ benchmark: Benchmark, using results: some PropertyMap<BenchVertex, DijkstraPaths.Value>) {
        benchmark.startMeasurement()
        for target in targets {
            for source in sources {
                blackHole(results[source].distance(to: target))
            }
        }
        benchmark.stopMeasurement()
    }
}

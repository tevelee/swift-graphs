import Benchmark
import Graphs

private enum Consumption: String, CaseIterable {
    case eager, firstTwo, collect

    func measure<S: Sequence>(
        _ benchmark: Benchmark,
        eager: @autoclosure () -> [S.Element],
        stream: @autoclosure () -> S
    ) {
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            switch self {
                case .eager: blackHole(eager())
                case .firstTwo: blackHole(Array(stream().prefix(2)))
                case .collect: blackHole(Array(stream()))
            }
        }
        benchmark.stopMeasurement()
    }
}

func registerLazyResultsBenchmarks() {
    // Limit setup time on CI. Every measured iteration creates its own iterator.
    let config = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 2, maxDuration: .seconds(1), maxIterations: 40)
    for mode in Consumption.allCases {
        Benchmark("Results/SavedTies/12-diamonds/\(mode.rawValue)", configuration: config) { b in
            let graph = diamonds(12)
            let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            mode.measure(
                b,
                eager: saved.allPaths(to: 36, in: graph),
                stream: saved.paths(to: 36, in: graph)
            )
        }
        Benchmark("Results/Ties/12-diamonds/\(mode.rawValue)", configuration: config) { b in
            let graph = diamonds(12)
            mode.measure(
                b,
                eager: graph.allShortestPaths(from: 0, to: 36, using: .bfs().recordingAllPredecessors()),
                stream: graph.lazy.allShortestPaths(from: 0, to: 36, using: .bfs().recordingAllPredecessors())
            )
        }
        Benchmark("Results/Weak/1024-cycles/\(mode.rawValue)", configuration: config) { b in
            let graph = InlineGraph(vertices: Array(0 ..< 4096)) { v in [v % 4 == 3 ? v - 3 : v + 1] }
            mode.measure(
                b,
                eager: graph.connectedComponents(using: .dfs()).components,
                stream: graph.lazy.connectedComponents()
            )
        }
        Benchmark("Results/Tarjan/1024-cycles/\(mode.rawValue)", configuration: config) { b in
            let graph = InlineGraph(vertices: Array(0 ..< 4096)) { v in [v % 4 == 3 ? v - 3 : v + 1] }
            mode.measure(
                b,
                eager: graph.stronglyConnectedComponents(using: .tarjan()).components,
                stream: graph.lazy.stronglyConnectedComponents()
            )
        }
        Benchmark("Results/Cliques/7-parts-of-3/\(mode.rawValue)", configuration: config) { b in
            let vertices = Array(0 ..< 21)
            let graph = InlineGraph(vertices: vertices) { v in vertices.filter { $0 / 3 != v / 3 } }
            mode.measure(
                b,
                eager: graph.cliques().cliques,
                stream: graph.lazy.cliques()
            )
        }
        Benchmark("Results/Generations/DAG-4k-d8/\(mode.rawValue)", configuration: config) { b in
            let (graph, _) = makeDAG(n: 4_000, avgDegree: 8)
            mode.measure(
                b,
                eager: graph.topologicalGenerations()!,
                stream: graph.lazy.topologicalGenerations()
            )
        }
        Benchmark("Results/Rows/128-ring/\(mode.rawValue)", configuration: config) { b in
            let graph = InlineGraph(vertices: Array(0 ..< 128)) { v in [(v + 1) % 128] }
            mode.measure(
                b,
                eager: graph.vertices().map { DistanceRow(source: $0, distances: graph.shortestDistances(from: $0, using: .bfs()), isComplete: true) },
                stream: graph.lazy.shortestDistancesForAllPairs(repeating: .bfs())
            )
        }
        Benchmark("Results/PathRows/128-ring/\(mode.rawValue)", configuration: config) { b in
            let graph = InlineGraph(vertices: Array(0 ..< 128)) { v in [(v + 1) % 128] }
            mode.measure(
                b,
                eager: graph.vertices().map { graph.shortestPaths(from: $0, using: .bfs()) },
                stream: graph.lazy.shortestPathsForAllPairs(repeating: .bfs())
            )
        }
        Benchmark("Results/Prim/undirected-2k-d8/\(mode.rawValue)", configuration: config) { b in
            let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 8)
            let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
            mode.measure(
                b,
                eager: graph.minimumSpanningForest(using: .prim(weight: weight)).edges(),
                stream: graph.spanningTreeEdges(using: .prim(weight: weight))
            )
        }
        Benchmark("Results/Kruskal/undirected-2k-d8/\(mode.rawValue)", configuration: config) { b in
            let (graph, _) = makeUndirectedSparseGraph(n: 2_000, avgDegree: 8)
            let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
            mode.measure(
                b,
                eager: graph.minimumSpanningForest(using: .kruskal(weight: weight)).edges(),
                stream: graph.spanningTreeEdges(using: .kruskal(weight: weight))
            )
        }
    }

    // Compare reconstructing one route from the two saved row representations.
    Benchmark("Results/FirstPath/2048-diamonds/onePredecessor", configuration: config) { b in
        let graph = diamonds(2048)
        let saved = graph.shortestPaths(from: 0, using: .bfs())
        precondition(saved.path(to: 6144, in: graph)?.edges.count == 4096)
        b.startMeasurement()
        for _ in b.scaledIterations { blackHole(saved.path(to: 6144, in: graph)) }
        b.stopMeasurement()
    }
    Benchmark("Results/FirstPath/2048-diamonds/allPredecessors", configuration: config) { b in
        let graph = diamonds(2048)
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        precondition(saved.path(to: 6144, in: graph)?.edges.count == 4096)
        b.startMeasurement()
        for _ in b.scaledIterations { blackHole(saved.path(to: 6144, in: graph)) }
        b.stopMeasurement()
    }

    // Ten diamonds have 1,024 simple paths with a common suffix at each merge.
    for count in [2, 1024] {
        Benchmark("Results/DFSPaths/10-diamonds/prefix-\(count)", configuration: config) { b in
            let graph = diamonds(10)
            func enumerate() -> Int {
                graph.allPaths(from: 0, to: 30).prefix(count).reduce(0) { total, path in
                    total + path.edges.count
                }
            }
            precondition(enumerate() == count * 20)
            b.startMeasurement()
            for _ in b.scaledIterations { blackHole(enumerate()) }
            b.stopMeasurement()
        }
    }

    // Yen already takes a bound. Compare equal result counts in each pair.
    for k in [2, 16] {
        Benchmark("Results/Yen/8-diamonds/k-\(k)", configuration: config) { b in
            let graph = diamonds(8)
            b.startMeasurement()
            for _ in b.scaledIterations {
                blackHole(graph.kShortestPaths(from: 0, to: 24, k: k, using: .yen(weight: .unit)))
            }
        }
        Benchmark("Results/Yen/8-diamonds/prefix-\(k)", configuration: config) { b in
            let graph = diamonds(8)
            b.startMeasurement()
            for _ in b.scaledIterations {
                blackHole(Array(graph.allPaths(from: 0, to: 24, using: .yen(weight: .unit)).prefix(k)))
            }
        }
    }
}

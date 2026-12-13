import Benchmark
import Graphs

func registerTopologicalSortBenchmarks() {
    Benchmark("TopologicalSort/Kahn/DAG-10k-d8") { benchmark in
        let (graph, _) = makeDAG(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.topologicalSort(using: .kahn())
            blackHole(result)
        }
    }

    Benchmark("TopologicalSort/DFS/DAG-10k-d8") { benchmark in
        let (graph, _) = makeDAG(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.topologicalSort(using: .dfs())
            blackHole(result)
        }
    }

    Benchmark("TopologicalSort/PathCount/DAG-10k-d8") { benchmark in
        let (graph, vertices) = makeDAG(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.pathCount(from: vertices[0], to: vertices[9_999], as: Double.self))
        }
    }

    Benchmark("TopologicalSort/LongestPath/DAG-10k-d8") { benchmark in
        let (graph, vertices) = makeDAG(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.longestPath(from: vertices[0], to: vertices[9_999], weight: .property(\.weight)))
        }
    }

    Benchmark("TopologicalSort/Generations/DAG-10k-d8") { benchmark in
        let (graph, _) = makeDAG(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.topologicalGenerations())
        }
    }

    Benchmark("TopologicalSort/Reduction/DAG-1k-d8") { benchmark in
        let (graph, _) = makeDAG(n: 1_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.transitiveReduction())
        }
    }
}

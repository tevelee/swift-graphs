import Benchmark
import Graphs

func registerCentralityBenchmarks() {
    registerRankingBenchmarks()

    Benchmark("Centrality/PageRank/sparse-5k-d8") { benchmark in
        let (graph, _) = makeSparseGraph(n: 5_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.centrality(using: .pageRank())
            blackHole(result)
        }
    }

    Benchmark("Centrality/Closeness/sparse-500-d8") { benchmark in
        let (graph, _) = makeSparseGraph(n: 500, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.centrality(using: .closeness()))
        }
    }

    // Betweenness is O(V·E) — keep small.
    Benchmark("Centrality/Betweenness/sparse-500-d8") { benchmark in
        let (graph, _) = makeSparseGraph(n: 500, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.centrality(using: .betweenness())
            blackHole(result)
        }
    }

    // Cores that share storage slow each other down without changing a score. Compare these with one core.
    for cores in [1, 4] {
        Benchmark("Centrality/Closeness/sparse-2k-d8-cores-\(cores)") { benchmark in
            let (graph, _) = makeSparseGraph(n: 2_000, avgDegree: 8)
            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                blackHole(graph.centrality(using: .closeness().multicore(limit: cores)))
            }
        }

        Benchmark("Centrality/Betweenness/sparse-2k-d8-cores-\(cores)") { benchmark in
            let (graph, _) = makeSparseGraph(n: 2_000, avgDegree: 8)
            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                blackHole(graph.centrality(using: .betweenness().multicore(limit: cores)))
            }
        }
    }

    Benchmark("Centrality/Degree/sparse-10k-d8") { benchmark in
        let (graph, _) = makeSparseGraph(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.centrality(using: .degree())
            blackHole(result)
        }
    }
}

// The expected score at vertex 33 comes from iterating over the seed-42 edge
// list. A zero tolerance fixes the number of steps even after convergence.
private func registerRankingBenchmarks() {
    let config = Benchmark.Configuration(maxDuration: .seconds(1), maxIterations: 20)
    let cases: [(steps: Int, uniform: Double, weighted: Double)] = [
        (1, 0.0001636977142857143, 0.00018324460227448812),
        (100, 0.0001398672855352954, 0.00010948912240526081),
    ]
    for weighted in [false, true] {
        let kind = weighted ? "weighted" : "uniform"
        for sample in cases {
            let name = "Centrality/PageRank/\(kind)-steps-\(sample.steps)-sparse-5k-d8"
            Benchmark(name, configuration: config) { benchmark, fixture in
                let (graph, vertices) = fixture
                let algorithm = PageRankCentrality<BenchGraph>(maxIterations: sample.steps, tolerance: 0)
                let strategy = weighted ? algorithm.weighted(by: .property(\.weight)) : algorithm
                let scores = graph.centrality(using: strategy).values
                benchmark.stopMeasurement()
                let expected = weighted ? sample.weighted : sample.uniform
                precondition(scores.count == vertices.count)
                precondition(abs(scores.values.reduce(0, +) - 1) < 1e-10)
                precondition(abs(scores[vertices[33], default: 0] - expected) < 1e-12)
            } setup: {
                makeSparseGraph(n: 5_000, avgDegree: 8)
            }
        }

        Benchmark("Centrality/Eigenvector/\(kind)-steps-100-sparse-5k-d8", configuration: config) { benchmark, fixture in
            let (graph, vertices) = fixture
            let strength: CostDefinition<BenchGraph, Double> = weighted ? .property(\.weight) : .uniform(2)
            let scores = graph.centrality(using: .eigenvector(maxIterations: 100, tolerance: 0).weighted(by: strength)).values
            benchmark.stopMeasurement()
            let expected = weighted ? 0.10877166517467471 : 0.26392708961303973
            precondition(scores.count == vertices.count && scores.values.max() == 1)
            precondition(abs(scores[vertices[33], default: 0] - expected) < 1e-12)
        } setup: {
            makeSparseGraph(n: 5_000, avgDegree: 8)
        }
    }
}

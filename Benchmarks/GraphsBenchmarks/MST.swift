import Benchmark
import Graphs

func registerMSTBenchmarks() {
    registerSpanning("Kruskal") { .kruskal(weight: $0) }
    registerSpanning("Prim") { .prim(weight: $0) }
    registerSpanning("Boruvka") { .boruvka(weight: $0) }
}

// An independent weight-ordered union of the seed-42 links gives 87 components,
// including 82 isolates. All original weights are at most 100. A chain of heavier
// links connects the graph and any minimum tree uses exactly 86 of those links.
private let componentCount = 87
private let forestWeight = 141_186.34276481258
private let bridgeWeight = 101.0

private func registerSpanning<Strategy: MinimumSpanningForestAlgorithm<BenchGraph, Double>>(
    _ name: String,
    make: @escaping @Sendable (CostDefinition<BenchGraph, Double>) -> Strategy
) {
    for connected in [false, true] {
        let shape = connected ? "bridged-5k" : "undirected-5k-d8"
        Benchmark("MST/\(name)/\(shape)") { benchmark in
            var (graph, vertices) = makeUndirectedSparseGraph(n: 5_000, avgDegree: 8)
            if connected {
                for (u, v) in zip(vertices, vertices.dropFirst()) {
                    graph.addEdge(from: u, to: v) { $0.weight = bridgeWeight }
                    graph.addEdge(from: v, to: u) { $0.weight = bridgeWeight }
                }
            }

            let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
            var tree: MinimumSpanningTree<BenchGraph, Double>?
            benchmark.startMeasurement()
            for _ in benchmark.scaledIterations {
                tree = graph.minimumSpanningTree(using: make(weight))
                blackHole(tree)
            }
            benchmark.stopMeasurement()
            if connected {
                guard let tree else { preconditionFailure("Expected a spanning tree") }
                precondition(tree.vertexCount == vertices.count && tree.edgeCount == vertices.count - 1)
                let expected = forestWeight + Double(componentCount - 1) * bridgeWeight
                precondition(abs(tree.totalWeight! - expected) < 1e-6)
            } else {
                precondition(tree == nil)
            }
        }
    }

    Benchmark("MSF/\(name)/undirected-5k-d8") { benchmark in
        let (graph, vertices) = makeUndirectedSparseGraph(n: 5_000, avgDegree: 8)
        let weight: CostDefinition<BenchGraph, Double> = .property(\.weight)
        var forest: MinimumSpanningForest<BenchGraph, Double>?
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            forest = graph.minimumSpanningForest(using: make(weight))
            blackHole(forest)
        }
        benchmark.stopMeasurement()
        guard let forest else { preconditionFailure("Expected a spanning forest") }
        precondition(forest.vertexCount == vertices.count && forest.edgeCount == vertices.count - componentCount)
        precondition(abs(forest.totalWeight! - forestWeight) < 1e-6)
    }
}

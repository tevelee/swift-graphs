import Benchmark
import Graphs

func registerTopologicalSortBenchmarks() {
    registerPropagation("path-16384", depth: 16_383) { PathGraph(vertexCount: 16_384) }
    registerPropagation("diamonds-4096", depth: 8192) { diamonds(4096).acyclicView()! }

    Benchmark("TopologicalSort/Kahn/DAG-10k-d8") { benchmark in
        let (graph, _) = makeDAG(n: 10_000, avgDegree: 8)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let result = graph.topologicalSort(using: .kahn())
            blackHole(result)
        }
    }

    Benchmark("TopologicalSort/PrioritizedKahn/DAG-10k-d8") { benchmark in
        let (graph, vertices) = makeDAG(n: 10_000, avgDegree: 8)
        let rank = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
        let strategy = Kahn<BenchGraph>().prioritizing { rank[$0]! < rank[$1]! }
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.topologicalSort(using: strategy))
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

private func registerPropagation<G: TopologicallyOrderedGraph>(
    _ name: String,
    depth: Int,
    make: @escaping () -> G
) where G.VertexDescriptor == Int {
    Benchmark("Propagation/Indexed/\(name)") { benchmark, graph in
        let last = graph.vertexCount - 1
        var complete = false
        var labels = IndexedPropertyMap<Int, Int>(count: graph.vertexCount, repeating: 0)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            complete = graph.propagate(storingIn: &labels, along: { value, _ in value + 1 }, combining: max)
            blackHole(labels)
        }
        benchmark.stopMeasurement()
        precondition(complete && labels[last] == depth)
    } setup: {
        make()
    }
    Benchmark("Propagation/Dictionary/\(name)") { benchmark, graph in
        let last = graph.vertexCount - 1
        var labels: [Int: Int]?
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            labels = graph.propagated(initial: { _ in 0 }, along: { value, _ in value + 1 }, combining: max)
            blackHole(labels)
        }
        benchmark.stopMeasurement()
        precondition(labels?[last] == depth)
    } setup: {
        make()
    }
}

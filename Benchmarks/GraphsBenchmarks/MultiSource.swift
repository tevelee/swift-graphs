import Benchmark
import Graphs

/// Four roots share one search. Each case runs a public entry point from outside the library,
/// where an unspecialized step costs several times as much as the search itself.
func registerMultiSourceBenchmarks() {
    let (graph, vertices) = makeSparseGraph(n: 10_000, avgDegree: 8)
    let roots = (0 ..< 4).map { vertices[$0 * 1_000] }
    let weight = CostDefinition<BenchGraph, UInt>.uniform(1)
    let steps = CostDefinition<BenchGraph, Int>.uniform(1)
    let reached = graph.fromAnyOf(roots).unweightedDistances()
    let farthest = vertices.max { reached[$0, default: 0] < reached[$1, default: 0] }!
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 50)

    Benchmark("MultiSource/Distances/BFS", configuration: configuration) { _ in
        precondition(graph.fromAnyOf(roots).shortestDistances(using: .bfs()) == reached)
    }
    Benchmark("MultiSource/Distances/Dijkstra", configuration: configuration) { _ in
        precondition(graph.fromAnyOf(roots).shortestDistances(weight: weight).count == reached.count)
    }
    Benchmark("MultiSource/Distances/Dial", configuration: configuration) { _ in
        precondition(graph.fromAnyOf(roots).shortestDistances(using: .dial(maximumEdgeWeight: 1, weight: steps)) == reached)
    }
    Benchmark("MultiSource/Visits/UniformCost", configuration: configuration) { _ in
        var count = 0
        for visit in graph.fromAnyOf(roots).search(using: .uniformCostSearch(weight: weight)) {
            blackHole(visit.origin)
            count += 1
        }
        precondition(count == reached.count)
    }
    Benchmark("MultiSource/Path/BFS", configuration: configuration) { _ in
        precondition(graph.fromAnyOf(roots).shortestPath(to: farthest)?.edges.count == reached[farthest])
    }
    Benchmark("MultiSource/Forest/BFS", configuration: configuration) { _ in
        precondition(graph.fromAnyOf(roots).searchForest(using: .bfs())?.vertexCount == reached.count)
    }
    Benchmark("MultiSource/FlowField/BFS", configuration: configuration) { _ in
        let field = graph.flowField(toward: roots, using: .bfs())
        for vertex in vertices { blackHole(field.nextStep(from: vertex)) }
    }
}

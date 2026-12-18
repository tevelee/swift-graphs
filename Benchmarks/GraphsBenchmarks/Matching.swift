import Benchmark
import Graphs

private typealias Eligibility = BipartiteGraphView<InlineGraph<Int, SimpleEdge<Int>>>

// Keep both orientations and parallel choices in the same order for each solver.
private func makeEligibilityGraph(size: Int) -> Eligibility {
    var graph = InlineGraph<Int, SimpleEdge<Int>>()
    var random = SplitMix64(seed: 42)
    for vertex in 0 ..< 2 * size { _ = graph.addVertex(vertex) }
    for worker in 0 ..< size {
        for choice in 0 ..< 8 {
            let job = size + random.next(upperBound: size)
            let forward = choice.isMultiple(of: 2)
            _ = graph.addEdge(from: forward ? worker : job, to: forward ? job : worker)
        }
    }
    return graph.bipartiteView(partition: { $0 < size ? .left : .right })!
}

func registerMatchingBenchmarks() {
    Benchmark("Matching/HopcroftKarp/1200x1200-d8") { benchmark in
        let graph = makeEligibilityGraph(size: 1200)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.maximumMatching())
        }
    }

    Benchmark("Matching/PartnerMap/1200x1200-d8") { benchmark in
        let graph = makeEligibilityGraph(size: 1200)
        var partners = IndexedPropertyMap(count: graph.vertexCount, repeating: Int?.none)
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.maximumMatching(storingPartnersIn: &partners))
            blackHole(partners)
        }
    }

    Benchmark("Matching/Hungarian/1200x1200-d8") { benchmark in
        let graph = makeEligibilityGraph(size: 1200)
        let cost = CostDefinition<Eligibility, Int>.edge { ($0.source * 29 + $0.destination * 7) % 89 }
        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            blackHole(graph.maximumMatching(using: .hungarian(minimizing: cost)))
        }
    }
}

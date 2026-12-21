import Benchmark
import Graphs

func registerGenerationBenchmarks() {
    let config = Benchmark.Configuration(maxDuration: .seconds(1), maxIterations: 20)
    for (count, degree) in [(3000, 1), (2000, 4), (160, 120)] {
        let algorithm = BarabasiAlbert<AdjacencyList>(averageDegree: Double(degree))
        var edges = 0
        var candidates = 0
        for earlier in 0 ..< count {
            let draws = min(earlier, degree)
            edges += draws
            // Each draw removes one earlier vertex from the next candidate list.
            candidates += draws * (2 * earlier - draws + 1) / 2
        }
        let expectedEdges = edges
        for observed in [false, true] {
            let mode = observed ? "observed" : "plain"
            let expectedCandidates = observed ? candidates : 0
            let name = "Generation/BarabasiAlbert/\(mode)-n\(count)-d\(degree)"
            Benchmark(name, configuration: config) { benchmark in
                var rng = SplitMix64(seed: 42)
                var graph = AdjacencyList()
                var reported = 0
                let observer = AlgorithmObservation<BarabasiAlbert<AdjacencyList>.Event> { event in
                    if case .targetSelected(_, let available) = event { reported += available.count }
                }
                benchmark.startMeasurement()
                algorithm.appendRandomGraph(into: &graph, vertexCount: count, using: &rng, observation: observed ? observer : nil)
                benchmark.stopMeasurement()
                precondition(reported == expectedCandidates)
                checkPairs(graph, count: count, edges: expectedEdges)
            }
        }
    }

    for (count, degree, percent) in [(2048, 8, 0), (512, 8, 20), (512, 8, 100), (64, 62, 100)] {
        let name = "Generation/WattsStrogatz/n\(count)-d\(degree)-rewire\(percent)pct"
        let algorithm = WattsStrogatz<AdjacencyList>(averageDegree: Double(degree), rewiringProbability: Double(percent) / 100)
        Benchmark(name, configuration: config) { benchmark in
            var rng = SplitMix64(seed: 42)
            var graph = AdjacencyList()
            benchmark.startMeasurement()
            algorithm.appendRandomGraph(into: &graph, vertexCount: count, using: &rng)
            benchmark.stopMeasurement()
            checkPairs(graph, count: count, edges: count * (degree / 2))
        }
    }
}

private func checkPairs(_ graph: AdjacencyList, count: Int, edges: Int) {
    precondition(graph.vertexCount == count && graph.edgeCount == edges)
    let index = graph.vertexIndex()
    var pairs: Set<Int> = []
    for edge in graph.edges() {
        guard let source = graph.source(of: edge), let destination = graph.destination(of: edge),
            let a = index[source], let b = index[destination]
        else { preconditionFailure("Missing generated endpoint") }
        precondition(a != b)
        let key = min(a, b) * count + max(a, b)
        precondition(pairs.insert(key).inserted)
    }
    precondition(pairs.count == edges)
}

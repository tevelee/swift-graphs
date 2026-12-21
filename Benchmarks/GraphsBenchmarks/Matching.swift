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
    registerMatchingLayerBenchmarks()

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

private enum MatchingShape: String, CaseIterable {
    case isolates, pairs, distinctFirst, sharedFirst, reroute, observedReroute

    var size: Int {
        switch self {
            case .distinctFirst, .sharedFirst: return 144
            default: return 1200
        }
    }

    func fixture() -> Eligibility {
        let n = size
        let graph = InlineGraph(vertices: 0 ..< (2 * n)) { worker -> [Int] in
            guard worker < n else { return [] }
            switch self {
                case .isolates: return []
                case .pairs: return [n + worker]
                case .distinctFirst: return (0 ..< n).map { n + (worker + $0) % n }
                case .sharedFirst: return Array(n ..< (2 * n))
                case .reroute, .observedReroute:
                    // The last worker needs the first job. Every earlier pair must shift.
                    return worker == n - 1 ? [n] : [n + worker, n + worker + 1]
            }
        }
        return graph.bipartiteView(partition: { $0 < n ? .left : .right })!
    }

    func check(_ count: Int, partner: (Int) -> Int?) {
        let n = size
        if self == .isolates {
            precondition(count == 0)
            for vertex in 0 ..< (2 * n) { precondition(partner(vertex) == nil) }
            return
        }
        precondition(count == n)
        for worker in 0 ..< n {
            guard let job = partner(worker) else { preconditionFailure("Missing worker") }
            precondition((n ..< (2 * n)).contains(job) && partner(job) == worker)
            switch self {
                case .pairs: precondition(job == n + worker)
                case .reroute, .observedReroute: precondition(job == n + (worker + 1) % n)
                default: break
            }
        }
    }
}

private func registerMatchingLayerBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for shape in MatchingShape.allCases {
        let name = "Matching/Layers/\(shape.rawValue)-\(shape.size)"
        Benchmark(name, configuration: configuration) { benchmark, graph in
            var longest = 0
            let result: MatchingResult<Int, SimpleEdge<Int>>
            benchmark.startMeasurement()
            if shape == .observedReroute {
                result = graph.maximumMatching(
                    using: .hopcroftKarp().observing { event in
                        if case .augmentingPathFound(let path) = event { longest = max(longest, path.count) }
                    }
                )
            } else {
                result = graph.maximumMatching()
            }
            benchmark.stopMeasurement()
            shape.check(result.matchingSize, partner: result.partner)
            if shape == .observedReroute { precondition(longest == 2 * shape.size - 1) }
        } setup: {
            shape.fixture()
        }

        if shape == .distinctFirst || shape == .reroute {
            Benchmark(name + "-indexed", configuration: configuration) { benchmark, graph in
                var partners = IndexedPropertyMap(count: graph.vertexCount, repeating: Int?.none)
                benchmark.startMeasurement()
                let count = graph.maximumMatching(storingPartnersIn: &partners)
                benchmark.stopMeasurement()
                shape.check(count) { partners[$0] }
            } setup: {
                shape.fixture()
            }
        }
    }
}

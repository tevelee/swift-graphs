import Benchmark
import Graphs

func registerMinimumCostFlowBenchmarks() {
    registerFlowDemandBenchmarks()
    Benchmark("MinCostFlow/Assignment/24") { benchmark in
        var graph = AdjacencyList()
        let source = graph.addVertex()
        let sink = graph.addVertex()
        let people = (0 ..< 24).map { _ in graph.addVertex() }
        let jobs = (0 ..< 24).map { _ in graph.addVertex() }

        func connect(_ from: BenchVertex, to: BenchVertex, cost: Double) {
            graph.addEdge(from: from, to: to) { $0.weight = cost }
        }
        for (personIndex, person) in people.enumerated() {
            connect(source, to: person, cost: 0)
            for (jobIndex, job) in jobs.enumerated() {
                let cost = (personIndex * jobIndex + personIndex + 2 * jobIndex) % 29
                connect(person, to: job, cost: Double(cost))
            }
        }
        for job in jobs { connect(job, to: sink, cost: 0) }

        benchmark.startMeasurement()
        for _ in benchmark.scaledIterations {
            let assignment = graph.flow(from: source, to: sink).minimumCost(capacity: .uniform(1.0), unitCost: .property(\.weight))
            blackHole(assignment)
        }
    }
}

private typealias DemandGraph = InlineGraph<Int, SimpleEdge<Int>>

private enum FlowDemand: String, CaseIterable {
    case zero, single, half, exact, maximum, unmet, isolates, reroute, observedReroute

    var demand: Int? {
        switch self {
            case .zero: return 0
            case .single: return 1
            case .half: return 150
            case .exact: return 300
            case .unmet: return 301
            default: return nil
        }
    }

    var reroutes: Bool { self == .reroute || self == .observedReroute }

    func fixture() -> DemandGraph {
        var graph = DemandGraph()
        let count = self == .isolates ? 10_000 : 602
        for vertex in 0 ..< count { _ = graph.addVertex(vertex) }
        // Workers 2...301 each have a corresponding job 300 positions later.
        for worker in 2 ... 301 {
            _ = graph.addEdge(from: 0, to: worker)
            _ = graph.addEdge(from: worker + 300, to: 1)
            if reroutes {
                // Both workers can take the even job. Only the even worker can take the odd job.
                _ = graph.addEdge(from: worker, to: (worker ^ 1) + 300)
                if worker.isMultiple(of: 2) { _ = graph.addEdge(from: worker, to: worker + 300) }
            } else {
                _ = graph.addEdge(from: worker, to: worker + 300)
            }
        }
        return graph
    }

    func check(_ result: MinimumCostFlowResult<Int, SimpleEdge<Int>, Int>, in graph: DemandGraph) {
        let flow = min(demand ?? 300, 300)
        precondition(result.flowValue == flow && result.isFeasible == (self != .unmet))
        precondition(result.totalCost == (reroutes ? 600 : flow * (flow + 1) / 2))
        for edge in graph.edges() {
            let used: Bool
            if reroutes {
                used = edge.source == 0 || edge.destination == 1 || edge.destination != edge.source + 300
            } else {
                let worker = edge.source == 0 ? edge.destination : (edge.destination == 1 ? edge.source - 300 : edge.source)
                used = worker < 2 + flow
            }
            precondition(result.flow(through: edge) == (used ? 1 : 0))
        }
    }
}

private func registerFlowDemandBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for shape in FlowDemand.allCases {
        Benchmark("MinCostFlow/Demand/\(shape.rawValue)", configuration: configuration) { benchmark, graph in
            let cost = CostDefinition<DemandGraph, Int>.edge { edge in
                if edge.source == 0 || edge.destination == 1 { return 0 }
                if shape.reroutes { return edge.destination == edge.source + 300 ? 1 : 2 }
                return edge.source - 1
            }
            let algorithm = SuccessiveShortestPaths<DemandGraph, Int>(capacity: .uniform(1), unitCost: cost)
            var reversals = 0
            let result: MinimumCostFlowResult<Int, SimpleEdge<Int>, Int>
            benchmark.startMeasurement()
            if shape == .observedReroute {
                let observed = algorithm.observing { event in
                    if case .pathAugmentationStarted(let path) = event, path.edges.contains(nil) { reversals += 1 }
                }
                result = graph.flow(from: 0, to: 1).minimumCost(using: observed)
            } else {
                result = graph.flow(from: 0, to: 1).minimumCost(demand: shape.demand, using: algorithm)
            }
            benchmark.stopMeasurement()
            shape.check(result, in: graph)
            if shape == .observedReroute { precondition(reversals == 150) }
        } setup: {
            shape.fixture()
        }
    }
}

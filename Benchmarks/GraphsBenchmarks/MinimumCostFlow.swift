import Benchmark
import Graphs

func registerMinimumCostFlowBenchmarks() {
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
            let assignment = graph.minimumCostFlow(from: source, to: sink, capacity: .uniform(1.0), unitCost: .property(\.weight))
            blackHole(assignment)
        }
    }
}

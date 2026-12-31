import Benchmark
import Graphs

func registerResidualFlowBenchmarks() {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)

    for shape in FlowShape.allCases {
        let prefix = "ResidualFlow/\(shape.rawValue)"
        Benchmark("\(prefix)/Dinic", configuration: configuration) { benchmark, network in
            network.measure(benchmark, using: .dinic(capacity: .uniform(1)))
        } setup: {
            FlowFixture(shape)
        }

        // Every intermediate vertex in the wide graph yields a separate augmentation.
        // Dinic can handle them all in a single blocking flow.
        guard shape != .wide else { continue }
        Benchmark("\(prefix)/EdmondsKarp", configuration: configuration) { benchmark, network in
            network.measure(benchmark, using: .edmondsKarp(capacity: .uniform(1)))
        } setup: {
            FlowFixture(shape)
        }
        Benchmark("\(prefix)/FordFulkerson", configuration: configuration) { benchmark, network in
            network.measure(benchmark, using: .fordFulkerson(capacity: .uniform(1)))
        } setup: {
            FlowFixture(shape)
        }
        Benchmark("\(prefix)/MinimumCost", configuration: configuration) { benchmark, network in
            benchmark.startMeasurement()
            let result = network.graph.flow(from: network.source, to: network.sink).minimumCost(capacity: .uniform(1), unitCost: .uniform(1))
            benchmark.stopMeasurement()
            precondition(result.isFeasible && result.flowValue == network.flow && result.totalCost == network.cost)
            blackHole(result)
        } setup: {
            FlowFixture(shape)
        }
    }
}

private enum FlowShape: String, CaseIterable {
    case chain, isolated, dense, wide
}

private struct FlowFixture {
    let graph: AdjacencyList
    let source: AdjacencyList.VertexDescriptor
    let sink: AdjacencyList.VertexDescriptor
    let flow: Int
    let cost: Int

    init(_ shape: FlowShape) {
        var input = AdjacencyList()
        let count = shape == .dense ? 64 : 4_096
        let vertices = (0 ..< count).map { _ in input.addVertex() }
        source = vertices[0]
        sink = vertices[count - 1]
        switch shape {
            case .chain:
                for index in 1 ..< count {
                    input.addEdge(from: vertices[index - 1], to: vertices[index])
                }
                flow = 1
                cost = count - 1
            case .isolated:
                input.addEdge(from: source, to: sink)
                flow = 1
                cost = 1
            case .dense:
                for from in vertices {
                    for to in vertices where from != to {
                        input.addEdge(from: from, to: to)
                    }
                }
                // One direct edge and a two-edge route through every other vertex.
                flow = count - 1
                cost = 1 + 2 * (count - 2)
            case .wide:
                for middle in vertices.dropFirst().dropLast() {
                    input.addEdge(from: source, to: middle)
                    input.addEdge(from: middle, to: sink)
                }
                flow = count - 2
                cost = 2 * flow
        }
        graph = input
    }

    func measure(_ benchmark: Benchmark, using algorithm: some MaximumFlowAlgorithm<AdjacencyList, Int>) {
        benchmark.startMeasurement()
        let result = graph.flow(from: source, to: sink).maximum(using: algorithm)
        benchmark.stopMeasurement()
        precondition(result.flowValue == flow)
        do {
            try result.verify(in: graph, from: source, to: sink, capacity: .uniform(1))
        } catch {
            preconditionFailure("Invalid flow certificate: \(error)")
        }
    }
}

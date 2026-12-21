import Benchmark
import Graphs

func registerBidirectionalPrecisionBenchmarks() {
    register("double", weight: 0.25)
    register("float", weight: Float(0.25))
    register("rounded", weight: 0.1)
    register("integer", weight: 1)
}

private func register<Weight: Comparable & AdditiveArithmetic & Sendable>(_ name: String, weight: Weight) {
    let configuration = Benchmark.Configuration(metrics: [.wallClock, .mallocCountTotal], warmupIterations: 1, maxDuration: .seconds(1), maxIterations: 15)
    for shape in RouteShape.allCases {
        let path = "ShortestPath/BidirectionalDijkstra/precision/\(name)/\(shape.rawValue)"
        Benchmark(path, configuration: configuration) { benchmark, input in
            let search = BidirectionalDijkstra(on: input.graph, edgeWeight: .nonnegative(.value))
            benchmark.startMeasurement()
            let result = search.shortestPath(from: 0, to: shape.length)
            benchmark.stopMeasurement()
            precondition(result.totalDistance == .finite(input.distance))
            precondition(result.path?.vertices == input.vertices && result.path?.edges == input.edges)
        } setup: {
            PrecisionRoute(shape: shape, weight: weight)
        }
    }
}

private enum RouteShape: String, CaseIterable {
    case chain, dense, fan

    var length: Int {
        switch self {
            case .chain: 4_096
            case .dense: 192
            case .fan: 2_048
        }
    }
}

private struct PrecisionRoute<Weight: AdditiveArithmetic> {
    let graph: WeightedGraph<Int, Weight>
    let vertices: [Int]
    let edges: [KeyedEdge<Int>]
    let distance: Weight

    init(shape: RouteShape, weight: Weight) {
        let end = shape.length
        var input = WeightedGraph<Int, Weight>()
        for vertex in 0 ... end { input[vertex] = () }

        var route: [KeyedEdge<Int>] = []
        for vertex in 0 ..< end {
            let next = input.addEdge(from: vertex, to: vertex + 1, value: weight)!
            if shape == .dense {
                // Backward edges add relaxation work without shortening the chain.
                for earlier in 0 ..< vertex { _ = input.addEdge(from: vertex, to: earlier, value: weight) }
            }
            if shape == .fan {
                if vertex > 0 {
                    let shortcut = input.addEdge(from: 0, to: vertex, value: weight)!
                    if vertex == end - 1 { route = [shortcut, next] }
                }
            } else {
                route.append(next)
            }
        }
        graph = input
        vertices = shape == .fan ? [0, end - 1, end] : Array(0 ... end)
        edges = route
        // Repeated travel-order addition can round differently from multiplication.
        distance = route.reduce(.zero) { total, _ in total + weight }
    }
}

import Benchmark
import Graphs

private enum SearchCase: String, CaseIterable {
    case isolates, cycle, backtrack
}

private enum Strategy: String {
    case vf2, wl, enhanced
}

private struct SearchFixture {
    typealias Vertex = AdjacencyList.VertexDescriptor
    let graph: AdjacencyList
    let vertices: [Vertex]

    init(size: Int, shape: SearchCase) {
        var graph = AdjacencyList()
        let vertices = (0 ..< size).map { _ in graph.addVertex() }
        if shape == .cycle {
            for index in vertices.indices {
                graph.addEdge(from: vertices[index], to: vertices[(index + 1) % size])
            }
        }
        self.graph = graph
        self.vertices = vertices
    }
}

func registerIsomorphismBenchmarks() {
    for order in ParallelOrder.allCases { registerParallelEdges(order) }
    for size in [256, 2_048] {
        for shape in SearchCase.allCases {
            registerSearch(size: size, shape: shape, strategy: .vf2)
        }
    }
    registerSearch(size: 2_048, shape: .cycle, strategy: .wl)
    registerSearch(size: 2_048, shape: .cycle, strategy: .enhanced)
}

private func registerSearch(size: Int, shape: SearchCase, strategy: Strategy) {
    Benchmark("Isomorphism/\(strategy.rawValue)/\(shape.rawValue)-\(size)") { (benchmark: Benchmark, fixture: SearchFixture) in
        let graph = fixture.graph
        let vertices = fixture.vertices
        let last = vertices[size - 1]
        let previous = vertices[size - 2]
        var attempts = 0
        // A predicate forces the search even when the vertex lists already correspond.
        func compatible(_ source: SearchFixture.Vertex, _ target: SearchFixture.Vertex) -> Bool {
            attempts += 1
            if shape == .backtrack {
                if source == last { return target == previous }
                if source == previous { return target == previous || target == last }
            }
            return source == target
        }

        let mapping: [SearchFixture.Vertex: SearchFixture.Vertex]?
        benchmark.startMeasurement()
        switch strategy {
            case .vf2:
                mapping = graph.findIsomorphism(to: graph, using: .vf2().matchingVertices(compatible))
            case .wl:
                mapping = graph.findIsomorphism(to: graph, using: .weisfeilerLehman().matchingVertices(compatible))
            case .enhanced:
                mapping = graph.findIsomorphism(to: graph, using: .enhancedWeisfeilerLehman().matchingVertices(compatible))
        }
        benchmark.stopMeasurement()

        // Keep the intended search workload stable, including the failed last pair and retry.
        precondition(attempts == (shape == .backtrack ? size + 2 : size))
        precondition(mapping?.count == size)
        for vertex in vertices {
            if shape == .backtrack && vertex == previous {
                precondition(mapping?[vertex] == last)
            } else if shape == .backtrack && vertex == last {
                precondition(mapping?[vertex] == previous)
            } else {
                precondition(mapping?[vertex] == vertex)
            }
        }
    } setup: {
        SearchFixture(size: size, shape: shape)
    }
}

private enum ParallelOrder: String, CaseIterable {
    case aligned, swapped, rotated, shuffled, reassign
}

private func registerParallelEdges(_ order: ParallelOrder) {
    let count = 1024
    typealias Network = WeightedGraph<Int, Int>
    Benchmark("Isomorphism/parallel/\(order.rawValue)-\(count)") { (benchmark: Benchmark, graph: Network) in
        var partners = Array(0 ..< count)
        switch order {
            case .aligned: break
            case .swapped, .reassign: partners.swapAt(0, 1)
            case .rotated: partners = Array(1 ..< count) + [0]
            case .shuffled:
                var random = SplitMix64(seed: 312)
                for i in (1 ..< count).reversed() {
                    partners.swapAt(i, random.next(upperBound: i + 1))
                }
        }
        let ambiguous = order == .reassign
        benchmark.startMeasurement()
        let found = graph.isIsomorphic(
            to: graph,
            using: .vf2().matchingEdges { left, right in
                let a = graph[left]
                let b = graph[right]
                return partners[a] == b || (ambiguous && a == 0 && b == 0)
            }
        )
        benchmark.stopMeasurement()
        precondition(found)
    } setup: {
        var graph = Network(vertices: [0, 1]) {}
        for label in 0 ..< count {
            graph.addEdge(from: 0, to: 1, value: label)
        }
        return graph
    }
}

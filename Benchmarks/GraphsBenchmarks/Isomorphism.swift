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

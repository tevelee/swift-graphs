import Benchmark
import Graphs

// The descriptors in a saved row can outlive their destinations.
private struct Star: IncidenceGraph, Sendable {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let edges: [Int]
    let removed: Bool

    @inline(never) func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? edges : [] }
    func source(of edge: Int) -> Int? { 0 }
    @inline(never) func destination(of edge: Int) -> Int? { removed ? nil : edge }
}

private struct StreamedStar: IncidenceGraph, Sendable {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let edges: [Int]
    func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
        AnyIterator((vertex == 0 ? edges : []).makeIterator())
    }
    func outDegree(of vertex: Int) -> Int { vertex == 0 ? edges.count : 0 }
    func source(of edge: Int) -> Int? { 0 }
    func destination(of edge: Int) -> Int? { edge }
}

func registerProductRowBenchmarks() {
    let width = 64
    let edges = Array(1 ... width)
    let star = Star(edges: edges, removed: false)
    let removed = Star(edges: edges, removed: true)
    let stream = StreamedStar(edges: edges)
    let sum = width * (width + 1) / 2
    let batch = Benchmark.Configuration(scalingFactor: .kilo)

    Benchmark("ProductRows/Tensor/64", configuration: batch) { benchmark in
        measure(benchmark, star.tensorProduct(with: star), expected: 2 * width * sum)
    }
    Benchmark("ProductRows/Strong/64", configuration: batch) { benchmark in
        measure(benchmark, star.strongProduct(with: star), expected: 2 * (width + 1) * sum)
    }
    Benchmark("ProductRows/Tensor/64-streamed", configuration: batch) { benchmark in
        measure(benchmark, stream.tensorProduct(with: stream), expected: 2 * width * sum)
    }
    Benchmark("ProductRows/Strong/64-streamed", configuration: batch) { benchmark in
        measure(benchmark, stream.strongProduct(with: stream), expected: 2 * (width + 1) * sum)
    }
    Benchmark("ProductRows/Tensor/64-removed", configuration: batch) { benchmark in
        measure(benchmark, star.tensorProduct(with: removed), expected: 0)
    }
}

private func measure<G: IncidenceGraph>(_ benchmark: Benchmark, _ graph: G, expected: Int)
where G.VertexDescriptor == Pair<Int, Int>, G.EdgeDescriptor == SimpleEdge<Pair<Int, Int>> {
    var total = 0
    benchmark.startMeasurement()
    for _ in benchmark.scaledIterations {
        total = 0
        for edge in graph.outgoingEdges(of: .init(0, 0)) {
            total &+= edge.destination.first &+ edge.destination.second
        }
        blackHole(total)
    }
    benchmark.stopMeasurement()
    precondition(total == expected)
}

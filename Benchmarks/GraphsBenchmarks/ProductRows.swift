import Benchmark
import Graphs

func registerProductRowBenchmarks() {
    let width = 64
    let edges = Array(1 ... width)
    let star = ProductStar(edges: edges, removed: false)
    let removed = ProductStar(edges: edges, removed: true)
    let stream = StreamedProductStar(edges: edges)
    let sum = width * (width + 1) / 2
    let batch = Benchmark.Configuration(scalingFactor: .kilo)

    Benchmark("ProductRows/Tensor/64", configuration: batch) { benchmark in
        measure(benchmark, star.products(with: star).tensor(), expected: 2 * width * sum)
    }
    Benchmark("ProductRows/Strong/64", configuration: batch) { benchmark in
        measure(benchmark, star.products(with: star).strong(), expected: 2 * (width + 1) * sum)
    }
    Benchmark("ProductRows/Tensor/64-streamed", configuration: batch) { benchmark in
        measure(benchmark, stream.products(with: stream).tensor(), expected: 2 * width * sum)
    }
    Benchmark("ProductRows/Strong/64-streamed", configuration: batch) { benchmark in
        measure(benchmark, stream.products(with: stream).strong(), expected: 2 * (width + 1) * sum)
    }
    Benchmark("ProductRows/Tensor/64-streamed-left", configuration: batch) { benchmark in
        measure(benchmark, stream.products(with: star).tensor(), expected: 2 * width * sum)
    }
    Benchmark("ProductRows/Tensor/64-streamed-right", configuration: batch) { benchmark in
        measure(benchmark, star.products(with: stream).tensor(), expected: 2 * width * sum)
    }
    Benchmark("ProductRows/Strong/64-streamed-left", configuration: batch) { benchmark in
        measure(benchmark, stream.products(with: star).strong(), expected: 2 * (width + 1) * sum)
    }
    Benchmark("ProductRows/Strong/64-streamed-right", configuration: batch) { benchmark in
        measure(benchmark, star.products(with: stream).strong(), expected: 2 * (width + 1) * sum)
    }
    Benchmark("ProductRows/Tensor/64-removed", configuration: batch) { benchmark in
        measure(benchmark, star.products(with: removed).tensor(), expected: 0)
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

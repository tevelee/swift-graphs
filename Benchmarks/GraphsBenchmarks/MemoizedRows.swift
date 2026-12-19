import Benchmark
import Graphs

func registerMemoizedRowBenchmarks() {
    registerDerivedAdjacencyBenchmarks()
    for size in [8, 512] {
        let name = "Memoization/Rows/\(size)"
        Benchmark("\(name)/unbounded") { benchmark, graph in
            measureRows(benchmark, graph, size: size, expected: 3 * size)
        } setup: {
            let graph = ring(size).memoized()
            for v in 0 ..< size { _ = graph.outDegree(of: v) }
            return graph
        }
        Benchmark("\(name)/sorted-hit") { benchmark, graph in
            measureRows(benchmark, graph, size: size, expected: 6 * size - 3)
        } setup: {
            sortedSelection(size, warm: true)
        }
        Benchmark("\(name)/sorted-fill") { benchmark, graph in
            graph.invalidate()
            measureRows(benchmark, graph, size: size, expected: 6 * size - 3, passes: 1)
        } setup: {
            sortedSelection(size, warm: false)
        }
        Benchmark("\(name)/filtered-count") { benchmark, graph in
            benchmark.startMeasurement()
            let count = graph.filterEdges { $0.base.source != size / 2 }.edgeCount
            benchmark.stopMeasurement()
            precondition(count == 6 * size - 9)
        } setup: {
            sortedSelection(size, warm: true)
        }
    }
}

private typealias Ring = InlineGraph<Int, SimpleEdge<Int>>
private typealias Roads = UndirectedGraphView<IncomingEdgeIndex<Ring>>
private typealias Selection = InducedSubgraph<FilteredGraphView<Roads>>

private func ring(_ size: Int) -> Ring {
    Ring(vertices: 0 ..< size) { v in [(v + 1) % size, (v + 1) % size, v] }
}

private func sortedSelection(_ size: Int, warm: Bool) -> MemoizedGraph<OrderedIncidences<Selection>> {
    // Drop the three reverse incidences from the final source. The split
    // keeps every other orientation, including loops and parallel edges.
    let graph = ring(size).indexingIncomingEdges().undirected()
        .filterEdges { !$0.flipped || $0.base.source != size - 1 }
        .induced(by: 0 ..< size)
        .orderingOutgoingEdges { $0.base.destination > $1.base.destination }
        .memoized()
    if warm {
        for v in 0 ..< size { _ = graph.outDegree(of: v) }
    }
    return graph
}

private func measureRows<G: IncidenceGraph>(
    _ benchmark: Benchmark,
    _ graph: G,
    size: Int,
    expected: Int,
    passes: Int? = nil
) where G.VertexDescriptor == Int {
    let repetitions = passes ?? (8_192 / size)
    var total = 0
    benchmark.startMeasurement()
    for _ in 0 ..< repetitions {
        for vertex in 0 ..< size { total += graph.outDegree(of: vertex) }
    }
    benchmark.stopMeasurement()
    precondition(total == expected * repetitions)
}

private func registerDerivedAdjacencyBenchmarks() {
    for width in [4, 256] {
        let targets = (0 ..< width).map { $0 % 4 }
        for nested in [false, true] {
            for degrees in [false, true] {
                let name = "Memoization/Adjacency/\(width)/\(nested ? "nested" : "single")/\(degrees ? "degrees" : "neighbors")"
                Benchmark(name) { benchmark in
                    let input = LazyIncidenceGraph { (_: Int) in targets }
                    if nested {
                        measureAdjacency(benchmark, input.memoized(capacity: 1).memoized(), targets: targets, degrees: degrees)
                    } else {
                        measureAdjacency(benchmark, input.memoized(), targets: targets, degrees: degrees)
                    }
                }
            }
        }
    }
}

private func measureAdjacency<G: IncidenceGraph>(
    _ benchmark: Benchmark,
    _ graph: MemoizedGraph<G>,
    targets: [Int],
    degrees: Bool
) where G.VertexDescriptor == Int {
    let vertices = 0 ..< 128
    var total = 0
    benchmark.startMeasurement()
    for vertex in vertices { total += graph.adjacentVertices(of: vertex).count }
    for vertex in vertices {
        total += degrees ? graph.outDegree(of: vertex) : graph.adjacentVertices(of: vertex).count
    }
    benchmark.stopMeasurement()
    precondition(total == 2 * vertices.count * targets.count)
    precondition(graph.adjacentVertices(of: 0) == targets)
}

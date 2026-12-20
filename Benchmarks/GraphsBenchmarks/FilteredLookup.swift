import Benchmark
import Graphs

func registerFilteredLookupBenchmarks() {
    for width in [8, 128] {
        for shape in LookupShape.allCases {
            let name = "FilteredLookup/width-\(width)/\(shape.rawValue)"
            let queries: [Query] = shape == .sorted ? Query.allCases : [.last, .miss]
            for query in queries {
                Benchmark("\(name)/\(query.rawValue)") { (benchmark: Benchmark, row: (targets: [Int], edges: [Int])) in
                    // Each sample needs fresh iterators and caches, even after warmup.
                    let inputs = (0 ..< (8_192 / width)).map { _ in LookupRow(row.targets, edges: row.edges) }
                    if shape == .sorted {
                        let graphs = inputs.map { $0.orderingOutgoingEdges(by: <).filterEdges { $0 != 0 }.memoized() }
                        measure(benchmark, query, inputs, graphs)
                    } else {
                        let graphs = inputs.map { $0.filterEdges { $0 != 0 }.memoized() }
                        measure(benchmark, query, inputs, graphs)
                    }
                } setup: {
                    let targets = shape.destinations(width: width)
                    let edges = shape == .sorted ? Array(targets.indices.reversed()) : Array(targets.indices)
                    return (targets: targets, edges: edges)
                }
            }
        }
    }

    // Isolate the ordered row scan from the cost of filtering each edge.
    for width in [8, 128, 8_192] {
        let queries: [Query] = width == 8_192 ? [.afterTraversal, .repeated] : [.afterTraversal, .repeated, .advancing]
        for query in queries {
            let name = "OrderedLookup/width-\(width)/\(query.rawValue)"
            Benchmark(name) { (benchmark: Benchmark, row: (targets: [Int], edges: [Int])) in
                let inputs = (0 ..< (8_192 / width)).map { _ in LookupRow(row.targets, edges: row.edges) }
                let graphs = inputs.map { $0.orderingOutgoingEdges(by: <).memoized() }
                measure(benchmark, query, inputs, graphs, firstVisible: 0)
            } setup: {
                (Array(1 ... width), Array((0 ..< width).reversed()))
            }
        }
    }
}

func registerSelectedListingBenchmarks() {
    for width in [32, 8_192] {
        for nested in [false, true] {
            for first in [true, false] {
                let name = "Memoization/Selection/\(width)/\(nested ? "nested" : "single")/\(first ? "first" : "count")"
                Benchmark(name) { benchmark in
                    let targets = Array(repeating: 1, count: width)
                    let edges = Array(targets.indices)
                    let inputs = (0 ..< 16).map { _ in LookupRow(targets, edges: edges) }
                    let graphs = inputs.map { $0.induced(by: [0, 1]).memoized() }
                    if nested {
                        measureListing(benchmark, inputs, graphs.map { $0.memoized() }, first: first)
                    } else {
                        measureListing(benchmark, inputs, graphs, first: first)
                    }
                }
            }
        }
    }
}

private func measureListing<G: EdgeListGraph>(
    _ benchmark: Benchmark,
    _ inputs: [LookupRow],
    _ graphs: [G],
    first: Bool
) where G.EdgeDescriptor == Int {
    var answers = Array(repeating: -1, count: graphs.count)
    benchmark.startMeasurement()
    for index in graphs.indices {
        let graph = graphs[index]
        answers[index] = first ? (graph.edges().first { _ in true } ?? -1) : graph.edgeCount
    }
    benchmark.stopMeasurement()

    for (answer, input) in zip(answers, inputs) {
        precondition(answer == (first ? 0 : input.targets.count))
        // Probe the next unread edge without instrumenting the timed loop.
        precondition(input.reads == 1 && input.iterator.next() == (first ? 1 : nil))
    }
}

private enum LookupShape: String, CaseIterable {
    case direct, sorted, parallel, interleaved

    // Only the last edge reaches the final destination. Earlier edges
    // either have distinct targets, share one, or cycle through three.
    func destinations(width: Int) -> [Int] {
        switch self {
            case .direct, .sorted: return Array(1 ... width)
            case .parallel: return Array(repeating: 1, count: width - 1) + [width]
            case .interleaved: return (0 ..< (width - 1)).map { 1 + $0 % 3 } + [width]
        }
    }
}

private enum Query: String, CaseIterable {
    case first, last, miss, traversal
    case afterTraversal = "after-traversal"
    case repeated, advancing
}

// The descriptor is the edge's position in ascending order. Opening the
// source again returns the same iterator at its current position.
private final class LookupRow: IncidenceGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let targets: [Int]
    let iterator: AnyIterator<Int>
    private(set) var reads = 0

    init(_ targets: [Int], edges: [Int]) {
        self.targets = targets
        iterator = AnyIterator(edges.makeIterator())
    }

    func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
        guard vertex == 0 else { return AnyIterator { nil } }
        reads += 1
        return iterator
    }

    func outDegree(of vertex: Int) -> Int { vertex == 0 ? targets.count : 0 }
    func source(of edge: Int) -> Int? { 0 }
    func destination(of edge: Int) -> Int? { targets[edge] }
}

private func measure<G: IncidenceGraph & EdgeLookupGraph>(
    _ benchmark: Benchmark,
    _ query: Query,
    _ inputs: [LookupRow],
    _ graphs: [G],
    firstVisible: Int = 1
) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int, G.OutgoingEdges == [Int] {
    let targets = inputs[0].targets
    let width = targets.count
    let destination: Int
    switch query {
        case .first: destination = targets[firstVisible]
        case .miss: destination = width + 1
        case .last, .afterTraversal, .repeated, .traversal, .advancing: destination = width
    }
    let visible = Array(firstVisible ..< width)
    let expected = query == .traversal ? visible.count : visible.first { targets[$0] == destination }
    switch query {
        case .afterTraversal, .advancing:
            for graph in graphs { precondition(graph.outgoingEdges(of: 0) == visible) }
        case .repeated:
            for graph in graphs { precondition(graph.edge(from: 0, to: destination) == expected) }
        case .first, .last, .miss, .traversal:
            precondition(inputs.allSatisfy { $0.reads == 0 })
    }
    // The sorted fixture has a distinct destination for each visible edge.
    // Keep every result so a skipped or repeated match cannot hide in a sum.
    let stride = query == .advancing ? visible.count : 1
    var answers: [Int?] = Array(repeating: nil, count: graphs.count * stride)
    benchmark.startMeasurement()
    if query == .advancing {
        for index in graphs.indices {
            let graph = graphs[index]
            for offset in visible.indices {
                answers[index * stride + offset] = graph.edge(from: 0, to: targets[visible[offset]])
            }
        }
    } else if query == .traversal {
        for index in graphs.indices { answers[index] = graphs[index].outDegree(of: 0) }
    } else {
        for index in graphs.indices { answers[index] = graphs[index].edge(from: 0, to: destination) }
    }
    benchmark.stopMeasurement()

    if query == .advancing {
        for index in answers.indices { precondition(answers[index] == visible[index % stride]) }
    } else {
        precondition(answers.allSatisfy { $0 == expected })
    }
    precondition(inputs.allSatisfy { $0.reads == 1 })
    for (input, graph) in zip(inputs, graphs) {
        precondition(graph.edge(from: 0, to: targets[firstVisible]) == firstVisible)
        precondition(graph.outgoingEdges(of: 0) == visible && input.reads == 1)
    }
}

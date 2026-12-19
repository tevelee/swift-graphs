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
    case repeated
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
    _ graphs: [G]
) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int, G.OutgoingEdges == [Int] {
    let targets = inputs[0].targets
    let width = targets.count
    let destination: Int
    switch query {
        case .first: destination = targets[1]
        case .miss: destination = width + 1
        case .last, .afterTraversal, .repeated, .traversal: destination = width
    }
    let visible = Array(1 ..< width)
    let expected = query == .traversal ? visible.count : visible.first { targets[$0] == destination }
    switch query {
        case .afterTraversal:
            for graph in graphs { precondition(graph.outgoingEdges(of: 0) == visible) }
        case .repeated:
            for graph in graphs { precondition(graph.edge(from: 0, to: destination) == expected) }
        case .first, .last, .miss, .traversal:
            precondition(inputs.allSatisfy { $0.reads == 0 })
    }
    var answers: [Int?] = Array(repeating: nil, count: graphs.count)
    benchmark.startMeasurement()
    if query == .traversal {
        for index in graphs.indices { answers[index] = graphs[index].outDegree(of: 0) }
    } else {
        for index in graphs.indices { answers[index] = graphs[index].edge(from: 0, to: destination) }
    }
    benchmark.stopMeasurement()

    precondition(answers.allSatisfy { $0 == expected } && inputs.allSatisfy { $0.reads == 1 })
    for (input, graph) in zip(inputs, graphs) {
        precondition(graph.edge(from: 0, to: targets[1]) == 1)
        precondition(graph.outgoingEdges(of: 0) == visible && input.reads == 1)
    }
}

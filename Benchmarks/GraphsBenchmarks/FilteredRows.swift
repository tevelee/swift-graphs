import Benchmark
import Graphs

func registerFilteredRowBenchmarks() {
    for width in [8, 128] {
        let input = LoopRows(width: width)
        let name = "FilteredRows/width-\(width)"

        // Run both variants in a task. Build fresh views so each measurement
        // includes the first symmetry check and replay of the incoming rows.
        Benchmark("\(name)/direct") { benchmark async in
            measure(benchmark, input.undirected())
        }
        Benchmark("\(name)/direct-cancellable") { benchmark async throws in
            try input.undirected().withTaskCancellation { measure(benchmark, $0) }
        }
        Benchmark("\(name)/nested") { benchmark async in
            let inner = input.undirected().orderingOutgoingEdges { $0.base > $1.base }.filterEdges { _ in true }
            measure(benchmark, inner)
        }
        Benchmark("\(name)/nested-cancellable") { benchmark async throws in
            let inner = input.undirected().orderingOutgoingEdges { $0.base > $1.base }.filterEdges { _ in true }
            try inner.withTaskCancellation { measure(benchmark, $0) }
        }
    }
}

private func measure<G: UndirectedIncidenceGraph & BidirectionalGraph & VertexListGraph>(_ benchmark: Benchmark, _ graph: G)
where G.VertexDescriptor == Int {
    benchmark.startMeasurement()
    let outer = graph.filterEdges { _ in true }
    let symmetric = outer.exposesBothIncidences
    let count = graph.vertices().reduce(0) { $0 + outer.inDegree(of: $1) }
    benchmark.stopMeasurement()
    precondition(symmetric && count == 2 * LoopRows.loopCount)
}

// No edge list. Checking symmetry requires the outgoing incidences of every
// vertex. Each loop contributes two orientations with one common identity.
private struct LoopRows: BidirectionalGraph, VertexListGraph, Sendable {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    static let loopCount = 8_192
    let width: Int
    let rows: [[Int]]

    init(width: Int) {
        self.width = width
        rows = stride(from: 0, to: Self.loopCount, by: width).map { Array($0 ..< ($0 + width)) }
    }

    var vertexCount: Int { rows.count }
    func vertices() -> Range<Int> { rows.indices }
    func outgoingEdges(of vertex: Int) -> [Int] { rows[vertex] }
    func incomingEdges(of vertex: Int) -> [Int] { rows[vertex] }
    func source(of edge: Int) -> Int? { edge / width }
    func destination(of edge: Int) -> Int? { edge / width }
}

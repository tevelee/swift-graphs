import Graphs
import VerificationEngine
import VerificationModel

/// Repeated Bellman–Ford can read edges on every pass, but all sources share one vertex iterator.
final class BellmanFordRows: VertexListGraph, EdgeListGraph, IncidenceGraph {
    private let input: Input
    private let listing: AnyIterator<Int>
    private var listings = 0

    private init(_ input: Input) throws {
        guard input.isWellFormed else { throw ProbeError.invalidInput }
        self.input = input
        listing = AnyIterator(input.order.makeIterator())
    }

    var vertexCount: Int { input.count }
    func vertices() -> AnyIterator<Int> {
        listings += 1
        return listing
    }

    func edges() -> Range<Int> { input.edges.indices }
    func outgoingEdges(of vertex: Int) -> [Int] { input.edges.indices.filter { input.edges[$0].source == vertex } }
    func source(of edge: Int) -> Int? { input.edges[edge].source }
    func destination(of edge: Int) -> Int? { input.edges[edge].target }

    static var worker: WorkerOperation {
        WorkerOperation("distance/bellmanFordRows", setup: Self.init) { graph in
            let rows = graph.shortestPathRows(using: .bellmanFord(weight: .edge { graph.input.edges[$0].weight }))
            guard graph.listings == 0 else { throw Usage("eager vertex listing") }
            let results = Array(rows)
            guard graph.listings == 1, results.map(\.source) == graph.input.order else { throw Usage("incorrect source listing") }
            guard results.allSatisfy({ $0.isComplete && !$0.hasNegativeCycle }) else { throw Usage("expected finite shortest paths") }

            // NetworkX compares by vertex ID, independent of the order supplied to the iterator.
            var matrix = Array(repeating: [Int?](), count: graph.vertexCount)
            for (source, row) in zip(graph.input.order, results) {
                matrix[source] = (0 ..< graph.vertexCount).map { target in
                    if case .finite(let cost) = row.distance(to: target) { return cost }
                    return nil
                }
            }
            return matrix
        }
    }
}

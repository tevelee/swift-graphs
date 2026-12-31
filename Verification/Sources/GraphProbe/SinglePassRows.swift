import Graphs
import VerificationEngine
import VerificationModel

/// Repeated signed searches share a single-pass vertex listing. Bellman–Ford
/// also has one edge listing. SPFA can revisit individual outgoing rows.
final class SinglePassRows: VertexListGraph, EdgeListGraph, IncidenceGraph {
    private let input: Input
    private let vertexListing: AnyIterator<Int>
    private let edgeListing: AnyIterator<Int>
    private var listings = 0

    private init(_ input: Input) throws {
        guard input.isWellFormed else { throw ProbeError.invalidInput }
        self.input = input
        vertexListing = AnyIterator(input.order.makeIterator())
        edgeListing = AnyIterator(input.edges.indices.makeIterator())
    }

    var vertexCount: Int { input.count }
    var edgeCount: Int { input.edges.count }
    func vertices() -> AnyIterator<Int> {
        listings += 1
        return vertexListing
    }

    func edges() -> AnyIterator<Int> { edgeListing }
    func outgoingEdges(of vertex: Int) -> [Int] { input.edges.indices.filter { input.edges[$0].source == vertex } }
    func source(of edge: Int) -> Int? { input.edges[edge].source }
    func destination(of edge: Int) -> Int? { input.edges[edge].target }

    private var costs: CostDefinition<SinglePassRows, Int> { .edge { self.input.edges[$0].weight } }

    static var workers: [WorkerOperation] {
        [
            WorkerOperation("distance/bellmanFordRows", setup: Self.init) { try $0.distances(using: .bellmanFord(weight: $0.costs)) },
            WorkerOperation("distance/spfaRows", setup: Self.init) { try $0.distances(using: .spfa(weight: $0.costs)) },
        ]
    }

    private func distances(using strategy: some SingleSourceShortestPathAlgorithm<SinglePassRows, Int>) throws -> [[Int?]] {
        let rows = lazy.shortestPathsForAllPairs(repeating: strategy)
        guard listings == 0 else { throw Usage("eager vertex listing") }
        let results = Array(rows)
        guard listings == 1, results.map(\.source) == input.order else { throw Usage("incorrect source listing") }
        guard results.allSatisfy({ $0.isComplete && !$0.hasNegativeCycle }) else { throw Usage("expected finite shortest paths") }

        // NetworkX compares by vertex ID, independent of the order supplied to the iterator.
        var matrix = Array(repeating: [Int?](), count: vertexCount)
        for (source, row) in zip(input.order, results) {
            matrix[source] = (0 ..< vertexCount).map { target in
                if case .finite(let cost) = row.distance(to: target) { return cost }
                return nil
            }
        }
        return matrix
    }
}

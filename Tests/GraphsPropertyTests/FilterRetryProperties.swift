import Graphs
import Testing

struct FilterRetryProperties {
    private enum Fee: EdgeProperty { static let defaultValue = 0 }
    private enum Toll: VertexProperty { static let defaultValue = 0 }
    private enum Direction { case incoming, outgoing }
    private enum Read {
        case incoming, outgoing, lookup, reversedLookup

        var direction: Direction { self == .incoming || self == .reversedLookup ? .incoming : .outgoing }
    }

    /// The hub hands out the same iterator even after cancellation. Validation
    /// can visit the leaves' outgoing rows repeatedly without touching that input.
    private final class Star: BidirectionalGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let inward: Bool
        let mask: Int
        var stop: Int?
        var opens = 0
        private let hub = AnyIterator((0 ..< 4).makeIterator())

        init(inward: Bool, mask: Int) {
            self.inward = inward
            self.mask = mask
        }

        func vertices() -> [Int] { Array(0 ... 4) }
        var vertexCount: Int { 5 }
        func source(of edge: Int) -> Int? { inward ? edge + 1 : 0 }
        func destination(of edge: Int) -> Int? { inward ? 0 : edge + 1 }
        func inDegree(of vertex: Int) -> Int { inward ? (vertex == 0 ? 4 : 0) : (vertex == 0 ? 0 : 1) }
        func outDegree(of vertex: Int) -> Int { inward ? (vertex == 0 ? 0 : 1) : (vertex == 0 ? 4 : 0) }
        func incomingEdges(of vertex: Int) -> AnyIterator<Int> { row(vertex, incoming: true) }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { row(vertex, incoming: false) }

        private func row(_ vertex: Int, incoming: Bool) -> AnyIterator<Int> {
            if vertex == 0, incoming == inward {
                opens += 1
                return hub
            }
            return AnyIterator((vertex != 0 && incoming != inward ? [vertex - 1] : []).makeIterator())
        }

        func keep(_ edge: Int) -> Bool {
            if edge == stop { withUnsafeCurrentTask { $0?.cancel() } }
            return mask & (1 << edge) != 0
        }

        func filtered() throws -> FilteredGraphView<CancellableGraphView<Star>> {
            try withTaskCancellation { $0.filterEdges(where: keep) }
        }
    }

    @MainActor
    @Test func interruptedFiltersRetryTheWholeRow() async throws {
        try await check("filter") { try $0.filtered() }
        try await check("induced") { try $0.filtered().induced(by: 0 ... 4) }
        try await check("memoized then induced") { try $0.filtered().memoized().induced(by: 0 ... 4) }
        try await check("induced twice") { try $0.filtered().induced(by: 0 ... 4).induced(by: 0 ... 4) }
        try await check("retain then induce") { try $0.filtered().retainingEdges(0 ..< 4).induced(by: 0 ... 4) }
        try await check("induce then retain") { try $0.filtered().induced(by: 0 ... 4).retainingEdges(0 ..< 4) }
        try await check("cancel after filter") { try $0.filterEdges(where: $0.keep).withTaskCancellation { $0.induced(by: 0 ... 4) } }
        try await check("cancel after selection") { try $0.filterEdges(where: $0.keep).induced(by: 0 ... 4).withTaskCancellation { $0 } }
        try await check("outer filter") {
            try $0.filterEdges(where: $0.keep).induced(by: 0 ... 4).withTaskCancellation { $0.filterEdges { _ in true } }
        }

        try await check("sort", descending: .outgoing) { try $0.filtered().orderingOutgoingEdges(by: >) }
        try await check("sort then induce", descending: .outgoing) { try $0.filtered().orderingOutgoingEdges(by: >).induced(by: 0 ... 4) }
        try await check("induce then sort", descending: .outgoing) { try $0.filtered().induced(by: 0 ... 4).orderingOutgoingEdges(by: >) }

        func unused<G>(_ descriptor: Int, _ graph: G) -> Int {
            Issue.record("Reading incidences should not compute a property")
            return 0
        }
        try await check("edge property") { try $0.filtered().withEdgeProperty(for: Fee.self, unused) }
        try await check("vertex property") { try $0.filtered().withVertexProperty(for: Toll.self, unused) }
        try await check("edge property then induce") { try $0.filtered().withEdgeProperty(for: Fee.self, unused).induced(by: 0 ... 4) }
        try await check("vertex property then induce") { try $0.filtered().withVertexProperty(for: Toll.self, unused).induced(by: 0 ... 4) }
        try await check("edge property then sort and induce", descending: .outgoing) {
            try $0.filtered().withEdgeProperty(for: Fee.self, unused).orderingOutgoingEdges(by: >).induced(by: 0 ... 4)
        }
        try await check("both properties") { try $0.filtered().withVertexProperty(for: Toll.self, unused).withEdgeProperty(for: Fee.self, unused) }

        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            try await check("acyclic", reads: [.incoming]) { input in try #require(input.filtered().acyclicView()) }
        #endif
        try await check("bipartite", reads: [.incoming]) { input in
            try #require(input.filtered().bipartiteView { $0 == 0 ? .left : .right })
        }

        try await check("reverse", reads: [.incoming, .outgoing, .reversedLookup], reversed: true) { try $0.filtered().reversed() }
        try await check("reverse then sort", descending: .outgoing, reversed: true) { try $0.filtered().reversed().orderingOutgoingEdges(by: >) }
        try await check("induce before reversal", descending: .outgoing, reversed: true) {
            try $0.filtered().induced(by: 0 ... 4).reversed().orderingOutgoingEdges(by: >)
        }
        try await check("induce after reversal", descending: .outgoing, reversed: true) {
            try $0.filtered().reversed().induced(by: 0 ... 4).orderingOutgoingEdges(by: >)
        }
        try await check("memoize after reversal", descending: .outgoing, reversed: true) {
            try $0.filtered().reversed().memoized().orderingOutgoingEdges(by: >)
        }
        try await check("sort both ways", descending: .outgoing, reversed: true) {
            try $0.filtered().orderingOutgoingEdges(by: <).reversed().orderingOutgoingEdges(by: >)
        }
        try await check("induce after reversed sort", descending: .outgoing, reversed: true) {
            try $0.filtered().reversed().orderingOutgoingEdges(by: >).induced(by: 0 ... 4)
        }

        try await check("induce after both sorts", descending: .incoming, reversed: true) {
            try $0.filtered().orderingOutgoingEdges(by: >).reversed().orderingOutgoingEdges(by: <).induced(by: 0 ... 4)
        }
        try await check("retain after both sorts", descending: .incoming, reversed: true) {
            try $0.filtered().orderingOutgoingEdges(by: >).reversed().orderingOutgoingEdges(by: <).retainingEdges(0 ..< 4)
        }
        try await check("filter after both sorts", descending: .incoming, reversed: true) {
            try $0.filtered().orderingOutgoingEdges(by: >).reversed().orderingOutgoingEdges(by: <).filterEdges { _ in true }
        }
    }

    @MainActor
    @Test func interruptedRowsSurviveInnerEviction() async throws {
        // Reading a leaf evicts the hub only from the inner cache.
        try await check(
            "nested",
            betweenReads: { _ = $0.outDegree(of: 1) },
            view: {
                try $0.filtered().memoized(capacity: 1)
            }
        )
        try await check(
            "nested then induced",
            betweenReads: { _ = $0.base.outDegree(of: 1) },
            view: {
                try $0.filtered().memoized(capacity: 1).induced(by: 0 ... 4)
            }
        )
        try await check(
            "nested then retained",
            betweenReads: { _ = $0.base.outDegree(of: 1) },
            view: {
                try $0.filtered().memoized(capacity: 1).retainingEdges(0 ..< 4)
            }
        )
        try await check(
            "cancel after cache",
            betweenReads: { _ = $0.base.outDegree(of: 1) },
            view: {
                try $0.filterEdges(where: $0.keep).memoized(capacity: 1).withTaskCancellation { $0 }
            }
        )
        try await check(
            "cancel after cache then filter",
            betweenReads: { _ = $0.base.base.outDegree(of: 1) },
            view: {
                try $0.filterEdges(where: $0.keep).memoized(capacity: 1).withTaskCancellation { $0.filterEdges { _ in true } }
            }
        )
        try await check(
            "nested then reversed sort",
            descending: .outgoing,
            reversed: true,
            betweenReads: { _ = $0.base.base.outDegree(of: 1) },
            view: {
                try $0.filtered().memoized(capacity: 1).reversed().orderingOutgoingEdges(by: >)
            }
        )
    }

    @MainActor
    private func check<G: BidirectionalGraph & EdgeLookupGraph>(
        _ name: String,
        reads: [Read] = [.incoming, .outgoing, .lookup],
        descending: Direction? = nil,
        reversed: Bool = false,
        betweenReads: (G) -> Void = { _ in },
        view: (Star) throws -> G
    ) async throws where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
        for read in reads {
            for mask in 0 ..< 16 {
                var expected = (0 ..< 4).filter { mask & (1 << $0) != 0 }
                if read.direction == descending { expected.reverse() }
                for stop in 0 ..< 4 {
                    let input = Star(inward: (read.direction == .incoming) != reversed, mask: mask)
                    let graph = try view(input).memoized(capacity: 1)
                    input.stop = stop
                    let interrupted = await Task { @MainActor in
                        let empty: Bool
                        switch read {
                            case .incoming: empty = graph.incomingEdges(of: 0).isEmpty
                            case .outgoing: empty = graph.outgoingEdges(of: 0).isEmpty
                            case .lookup: empty = graph.edge(from: 0, to: 4) == nil
                            case .reversedLookup: empty = graph.edge(from: 4, to: 0) == nil
                        }
                        return Task.isCancelled && empty
                    }.value
                    input.stop = nil
                    betweenReads(graph.base)
                    let actual = read.direction == .incoming ? graph.incomingEdges(of: 0) : graph.outgoingEdges(of: 0)
                    if !interrupted || actual != expected || input.opens != 1 {
                        Issue.record(
                            "\(name), \(read), mask \(mask), stop \(stop), stopped \(interrupted), expected \(expected), got \(actual), opens \(input.opens)"
                        )
                        return
                    }
                }
            }
        }
    }
}

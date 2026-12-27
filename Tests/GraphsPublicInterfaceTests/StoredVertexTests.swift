import Graphs
import Testing

struct StoredVertexTests {
    private struct Stops<Listing: Collection>: VertexListGraph, IncidenceGraph {
        typealias VertexDescriptor = Listing.Element
        typealias EdgeDescriptor = Int
        let names: Listing
        func vertices() -> Listing { names }
        func outgoingEdges(of vertex: Listing.Element) -> [Int] { [] }
        func source(of edge: Int) -> Listing.Element? { nil }
        func destination(of edge: Int) -> Listing.Element? { nil }
    }

    @Test func equalSpellingsUseTheBytesOfTheListedName() throws {
        let stored = "\u{E9}"
        let query = "e\u{301}"
        #expect(stored == query && stored.utf8.count != query.utf8.count)

        func check<G: VertexListGraph & IncidenceGraph>(_ graph: G) throws where G.VertexDescriptor == String {
            for length in [2, 3] {
                let rule = { (name: String) in name.utf8.count == length }
                let visible = graph.filterVertices(where: rule)
                let expected = Array(visible.vertices()).contains(query)
                #expect(visible.contains(vertex: query) == expected)
                #expect(visible.vertices().contains(query) == expected)
                #expect(visible.induced(by: [query]).contains(vertex: query) == expected)
                try graph.withTaskCancellation { checked in
                    #expect(checked.filterVertices(where: rule).contains(vertex: query) == expected)
                }
                try visible.withTaskCancellation { checked in
                    #expect(checked.filterVertices { _ in true }.contains(vertex: query) == expected)
                }
            }
        }

        try check(WeightedGraph<String, UInt>(edges: [(stored, "B", 1)]))
        try check(InlineGraph(edges: [(stored, "B")]))
        try check(Stops(names: Set([stored])))
        try check(Stops(names: [stored: 1].keys))
        try check(Stops(names: [stored, query]))
    }

    @Test func aStoredNilIsDistinctFromAMissingVertex() {
        let graph = Stops(names: Set<Int?>([nil, 2]))
        var seen: [Int?] = []
        let filtered = graph.filterVertices {
            seen.append($0)
            return true
        }
        #expect(filtered.contains(vertex: nil))
        #expect(!filtered.contains(vertex: 1))
        #expect(seen == [nil])
    }

    @Test func aCancelledComparisonCannotReachThePredicate() async throws {
        final class Stop: Hashable {
            static func == (lhs: Stop, rhs: Stop) -> Bool {
                withUnsafeCurrentTask { $0?.cancel() }
                return lhs === rhs
            }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        try await Task {
            let stop = Stop()
            let graph = Stops(names: Set([stop]))
            let checked = try graph.withTaskCancellation { $0 }
            var calls = 0
            let filtered = checked.filterVertices { _ in
                calls += 1
                return true
            }
            #expect(!filtered.contains(vertex: stop))
            #expect(Task.isCancelled)
            #expect(calls == 0)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test(arguments: [true, false])
        func cancellationStopsBeforeTheNextEqualPair(checkFirst: Bool) async throws {
            try await Task {
                let factor = Stops(names: Array(repeating: 1, count: 8))
                let product = factor.cartesianProduct(with: factor)
                var calls = 0
                let keep = { (_: Pair<Int, Int>) in
                    calls += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                    return false
                }
                let query = Pair(1, 1)
                if checkFirst {
                    let checked = try product.withTaskCancellation { $0 }
                    #expect(!checked.filterVertices(where: keep).contains(vertex: query))
                } else {
                    let checked = try product.filterVertices(where: keep).withTaskCancellation { $0 }
                    #expect(!checked.contains(vertex: query))
                }
                #expect(Task.isCancelled)
                #expect(calls == 1)
            }.value
        }

        @Test func equalProductCoordinatesCanPassDifferentFilters() {
            let first = "\u{E9}"
            let second = "e\u{301}"
            let factor = Stops(names: [first, "B", second])
            let query = Pair(first, first)
            func check<G: VertexListGraph & IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Pair<String, String> {
                var visited: [Int] = []
                let visible = graph.filterVertices { pair in
                    let lengths = 10 * pair.first.utf8.count + pair.second.utf8.count
                    visited.append(lengths)
                    return lengths == 32
                }
                #expect(visible.contains(vertex: query))
                #expect(visited == [22, 23, 32])
            }
            check(factor.cartesianProduct(with: factor))
            check(factor.tensorProduct(with: factor))
            check(factor.strongProduct(with: factor))
            check(factor.lexicographicProduct(with: factor))
        }
    #endif
}

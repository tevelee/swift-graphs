import Graphs
import Testing

struct InducedEdgeListingTests {
    // Two parallel links, a loop and a spur. The mask selects individual incidences.
    private final class Roads: UndirectedIncidenceGraph, VertexListGraph {
        static let ends = [0, 1, 0, 1, 1, 1, 1, 2]
        let listing = AnyIterator([0, 1, 2, 3].makeIterator())
        let visible: [Int]
        var opened: [Int] = []
        var onIdentity: (Int) -> Void = { _ in }

        init(_ mask: Int) {
            visible = Self.ends.indices.filter { mask & (1 << $0) != 0 }
        }

        var vertexCount: Int { 4 }
        func vertices() -> AnyIterator<Int> { listing }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let first = !opened.contains(vertex)
            opened.append(vertex)
            return AnyIterator(visible.filter { first && Self.ends[$0] == vertex }.makeIterator())
        }

        func outDegree(of vertex: Int) -> Int { visible.filter { Self.ends[$0] == vertex }.count }
        func source(of edge: Int) -> Int? { Self.ends[edge] }
        func destination(of edge: Int) -> Int? { Self.ends[edge ^ 1] }
        func edgeIdentity(of edge: Int) -> Int {
            onIdentity(edge)
            return edge / 2
        }
        var exposesBothIncidences: Bool { visible.allSatisfy { visible.contains($0 ^ 1) } }
    }

    @Test func findingReverseIncidencesLeavesTheDestinationAvailable() {
        let input = Roads(255)
        let view = input.induced(byEdges: [0, 2, 4])
        #expect(view.vertices() == [0, 1])
        #expect(input.opened == [1])
        #expect(Array(view.outgoingEdges(of: 1)) == [1, 3, 4, 5])
        #expect(Array(view.edges()) == [0, 2, 4])
        #expect(input.opened == [1, 0])
    }

    // Only the identity is known to be hashable at this call site.
    private func retain<G: UndirectedIncidenceGraph>(_ graph: G, edges: [G.EdgeDescriptor]) -> SelectedEdges<G>
    where G.VertexDescriptor: Hashable {
        graph.retainingEdges(edges)
    }

    @Test(arguments: [false, true])
    func selectingLinksAfterRestrictionKeepsBothRowOrders(byIdentity: Bool) {
        for mask in 0 ..< 256 {
            let input = Roads(mask)
            let order = [1, 0, 2]
            let base = input.induced(by: order).orderingOutgoingEdges(by: >)
            let selected = input.visible.filter { $0.isMultiple(of: 2) || $0 == 5 }
            let view = byIdentity ? retain(base, edges: selected) : base.retainingEdges(selected)
            let symmetric = input.visible.allSatisfy { input.visible.contains($0 ^ 1) }
            let kept = [1, 3, 4, 5, 6, 0, 2, 7].filter {
                selected.contains($0) || (symmetric && selected.contains($0 ^ 1))
            }
            var seen: Set<Int> = []
            let paired = kept.allSatisfy { kept.contains($0 ^ 1) }
            let expected = paired ? kept.filter { seen.insert($0 / 2).inserted } : kept
            #expect(view.exposesBothIncidences == paired)
            let listed = Array(view.edges())
            let rows = order.flatMap { view.outgoingEdges(of: $0) }
            let sorted = order.flatMap { vertex in kept.filter { Roads.ends[$0] == vertex }.reversed() }
            if listed != expected || view.edgeCount != expected.count || rows != sorted || input.opened.sorted() != order.sorted() {
                Issue.record("Mask \(mask), expected \(expected), got \(listed), rows \(rows), opened \(input.opened)")
                return
            }
        }
    }

    @Test(arguments: [false, true])
    func memoizedSelectionKeepsTheSamePairsAcrossQueries(checkPairsFirst: Bool) {
        for mask in 0 ..< 256 {
            let input = Roads(mask)
            let selection = [1, 0, 2]
            let cached = input.induced(by: selection).memoized()
            let incidences = selection.flatMap { vertex in
                input.visible.filter { Roads.ends[$0] == vertex }
            }
            let paired = incidences.allSatisfy { incidences.contains($0 ^ 1) }
            var seen: Set<Int> = []
            let expected = paired ? incidences.filter { seen.insert($0 / 2).inserted } : incidences
            if checkPairsFirst {
                #expect(cached.exposesBothIncidences == paired)
            } else {
                _ = cached.outgoingEdges(of: 1)
            }
            let listed = Array(cached.edges())
            let symmetric = cached.exposesBothIncidences
            let count = cached.edgeCount
            let rows = selection.flatMap { cached.outgoingEdges(of: $0) }
            if listed != expected || symmetric != paired || count != expected.count || rows != incidences || input.opened.sorted() != selection.sorted() {
                Issue.record("Mask \(mask), expected \(expected), got \(listed), symmetric \(symmetric), rows \(rows), opened \(input.opened)")
                return
            }
        }
    }

    @Test func eachSelectedRowSuppliesBothSymmetryAndEnumeration() {
        for mask in 0 ..< 256 {
            for selection in [[1, 0, 2], [0, 1], [1, 3], [3, 2, 1]] {
                let roads = Roads(mask)
                let incidences = selection.flatMap { v in
                    roads.visible.filter { Roads.ends[$0] == v && selection.contains(Roads.ends[$0 ^ 1]) }
                }
                let paired = incidences.allSatisfy { incidences.contains($0 ^ 1) }
                var seen: Set<Int> = []
                let expected = paired ? incidences.filter { seen.insert($0 / 2).inserted } : incidences
                let actual = Array(roads.induced(by: selection).edges())
                if actual != expected || roads.opened != selection {
                    Issue.record("Mask \(mask), selection \(selection), expected \(expected), got \(actual), rows \(roads.opened)")
                    return
                }
            }
        }
    }

    @Test func filteringASelectionChecksAndListsTheSameRows() {
        for mask in 0 ..< 256 {
            let input = Roads(255)
            let order = [1, 0, 2]
            let view = input.induced(by: order).filterEdges { mask & (1 << $0) != 0 }
            let kept = [1, 3, 4, 5, 6, 0, 2, 7].filter { mask & (1 << $0) != 0 }
            let paired = kept.allSatisfy { kept.contains($0 ^ 1) }
            var seen: Set<Int> = []
            let expected = paired ? kept.filter { seen.insert($0 / 2).inserted } : kept
            #expect(view.exposesBothIncidences == paired)
            let listed = Array(view.edges())
            let count = view.edgeCount
            let rows = order.flatMap { view.outgoingEdges(of: $0) }
            if listed != expected || count != expected.count || rows != kept || input.opened != order {
                Issue.record("Mask \(mask), expected \(expected), got \(listed), count \(count), rows \(input.opened)")
                return
            }
        }
    }

    @Test(arguments: [false, true])
    func aCachedFilterProjectsPairsAfterApplyingItsPredicate(sorted: Bool) {
        for mask in 0 ..< 256 {
            let input = Roads(255)
            let selection = input.induced(by: [1, 0, 2])
            func check<G: UndirectedIncidenceGraph & EdgeListGraph>(_ graph: G) -> Bool
            where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
                let cached = graph.filterEdges { mask & (1 << $0) != 0 }.memoized()
                let kept = [1, 3, 4, 5, 6, 0, 2, 7].filter { mask & (1 << $0) != 0 }
                let paired = kept.allSatisfy { kept.contains($0 ^ 1) }
                var seen: Set<Int> = []
                let listing = paired ? kept.filter { seen.insert($0 / 2).inserted } : kept
                let row = kept.filter { Roads.ends[$0] == 1 }
                let actual = cached.outgoingEdges(of: 1)
                return actual == (sorted ? Array(row.reversed()) : row)
                    && Array(cached.edges()) == listing && cached.edgeCount == listing.count
                    && cached.exposesBothIncidences == paired && input.opened == [1, 0, 2]
            }
            if !(sorted ? check(selection.orderingOutgoingEdges(by: >)) : check(selection)) {
                Issue.record("Incorrect filtered selection at mask \(mask)")
                return
            }
        }
    }

    @Test(arguments: [0, 1, 4])
    func aFilteredSelectionSurvivesRowEviction(capacity: Int) {
        let input = Roads(255)
        let selected = input.induced(by: [1, 0, 2]).memoized(capacity: capacity)
        let view = selected.filterEdges { $0 < 6 }
        #expect(view.exposesBothIncidences)
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(view.edgeCount == 3)
        #expect(Array(view.outgoingEdges(of: 1)) == [1, 3, 4, 5])
        #expect(input.opened == [1, 0, 2])
    }

    @Test(arguments: [false, true])
    func aWarmSortedRowKeepsBothOrders(lookup: Bool) {
        let input = Roads(255)
        var comparisons = 0
        let saved = input.induced(by: [1, 0, 2]).orderingOutgoingEdges {
            comparisons += 1
            return $0 > $1
        }.memoized(capacity: 1)
        if lookup {
            #expect(saved.edge(from: 1, to: 0) == 3)
        } else {
            #expect(saved.outgoingEdges(of: 1) == [6, 5, 4, 3, 1])
        }
        let sorted = comparisons
        let view = saved.filterEdges { $0 < 6 }
        #expect(view.exposesBothIncidences)
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(Array(view.outgoingEdges(of: 1)) == [5, 4, 3, 1])
        #expect(comparisons == sorted)
        #expect(input.opened == [1, 0, 2])
    }

    @Test func aWarmListingSurvivesEvictionFromTheSourceCache() {
        let input = Roads(255)
        let saved = input.induced(by: [1, 0, 2]).orderingOutgoingEdges(by: >).memoized(capacity: 1)
        _ = saved.outgoingEdges(of: 1)
        let view = saved.filterEdges { $0 != 7 }
        #expect(!view.exposesBothIncidences)
        _ = saved.outgoingEdges(of: 3)
        #expect(Array(view.edges()) == [1, 3, 4, 5, 6, 0, 2])
        #expect(Array(view.outgoingEdges(of: 1)) == [6, 5, 4, 3, 1])
        #expect(input.opened == [1, 0, 2])
    }

    @Test(arguments: [false, true])
    func aNewFilterDoesNotReuseAnExpiredSelection(invalidate: Bool) {
        let input = Roads(255)
        let saved = input.induced(by: [1, 0, 2]).orderingOutgoingEdges(by: >).memoized(capacity: 1)
        _ = saved.outgoingEdges(of: 1)
        if invalidate {
            saved.invalidate()
        } else {
            _ = saved.outgoingEdges(of: 0)
        }
        // The supplier returns an empty row after its first read.
        let view = saved.filterEdges { _ in true }
        #expect(Array(view.edges()) == [0, 2, 7])
        #expect(Array(view.outgoingEdges(of: 1)).isEmpty)
        #expect(input.opened.filter { $0 == 1 }.count == 2)
    }

    @Test(arguments: [false, true])
    func aLaterWarmRowIsRetainedBeforeTheScanCanEvictIt(partial: Bool) {
        let input = Roads(255)
        let saved = input.induced(by: [1, 0, 2]).memoized(capacity: 1)
        if partial {
            #expect(saved.edge(from: 0, to: 1) == 0)
        } else {
            _ = saved.outgoingEdges(of: 0)
        }
        let view = saved.filterEdges { $0 < 6 }
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(view.exposesBothIncidences)
        #expect(view.edgeCount == 3)
        #expect(Array(view.outgoingEdges(of: 0)) == [0, 2])
        #expect(input.opened == [0, 1, 2])
    }

    @Test(arguments: [0, 1])
    func aLaterWarmSortedRowIsRetainedAcrossNestedCaches(capacity: Int) {
        let input = Roads(255)
        let selected = input.induced(by: [1, 0, 2])
        let first = selected.orderingOutgoingEdges(by: >).memoized(capacity: capacity)
        let saved = first.memoized(capacity: 1)
        _ = saved.outgoingEdges(of: 0)
        let view = saved.filterEdges { $0 < 6 }
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(Array(view.outgoingEdges(of: 0)) == [2, 0])
        #expect(input.opened == [0, 1, 2])
    }

    @Test func warmingAnOuterCacheAlsoWarmsTheInnerSortedRow() {
        let input = Roads(255)
        let inner = input.induced(by: [1, 0, 2]).orderingOutgoingEdges(by: >).memoized(capacity: 1)
        let outer = inner.memoized()
        #expect(outer.outgoingEdges(of: 1) == [6, 5, 4, 3, 1])
        #expect(inner.outgoingEdges(of: 1) == [6, 5, 4, 3, 1])
        #expect(input.opened == [1])
        inner.invalidate()
        let view = outer.filterEdges { $0 < 6 }
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(input.opened == [1, 0, 2])
    }

    @Test func nestedCachesKeepDifferentWarmRows() {
        let input = Roads(255)
        let inner = input.induced(by: [1, 0, 2]).memoized(capacity: 1)
        let outer = inner.memoized(capacity: 1)
        _ = outer.outgoingEdges(of: 0)
        _ = inner.outgoingEdges(of: 1)
        let view = outer.filterEdges { $0 < 6 }
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(Array(view.outgoingEdges(of: 0)) == [0, 2])
        #expect(input.opened == [0, 1, 2])
    }

    @MainActor
    @Test func interruptedPreloadKeepsTheOriginalSelectionForRetry() async throws {
        let input = Roads(255)
        var cancel = true
        let saved = try input.withTaskCancellation { graph in
            graph.induced(by: [1, 0, 2]).orderingOutgoingEdges {
                if cancel { withUnsafeCurrentTask { $0?.cancel() } }
                return $0 > $1
            }.memoized()
        }
        await Task { @MainActor in
            #expect(saved.outgoingEdges(of: 1).isEmpty)
        }.value
        cancel = false
        let view = saved.filterEdges { $0 < 6 }
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(Array(view.outgoingEdges(of: 1)) == [5, 4, 3, 1])
        #expect(input.opened == [1, 0, 2])
    }

    @Test func sortingRowsPreservesTheSelectionListing() {
        let input = Roads(255)
        var comparisons = 0
        let view = input.induced(by: [1, 0, 2]).orderingOutgoingEdges {
            comparisons += 1
            return $0 > $1
        }.filterEdges { $0 < 6 }
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(comparisons == 0)
        #expect(Array(view.outgoingEdges(of: 1)) == [5, 4, 3, 1])
        #expect(view.exposesBothIncidences)
        #expect(view.edgeCount == 3)
        #expect(input.opened == [1, 0, 2])
    }

    @Test func nestedViewsKeepRowsForANarrowerFilter() {
        let input = Roads(127)
        let view = input.induced(by: [1, 0, 2]).memoized().orderingOutgoingEdges(by: >).memoized(capacity: 1)
            .filterVertices { $0 != 2 }
        #expect(view.exposesBothIncidences)
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(Array(view.outgoingEdges(of: 1)) == [5, 4, 3, 1])
        let split = view.filterEdges { $0 != 3 }
        #expect(!split.exposesBothIncidences)
        #expect(Array(split.outgoingEdges(of: 1)) == [5, 4, 1])
        #expect(split.edgeCount == 5)
        #expect(input.opened == [1, 0])
    }

    @MainActor
    @Test func anInterruptedSortKeepsTheOriginalListing() async throws {
        let input = Roads(255)
        var cancel = true
        let view = try input.withTaskCancellation { graph in
            graph.induced(by: [1, 0, 2]).orderingOutgoingEdges {
                if cancel { withUnsafeCurrentTask { $0?.cancel() } }
                return $0 > $1
            }.filterEdges { $0 < 6 }
        }
        #expect(view.exposesBothIncidences)
        await Task { @MainActor in
            #expect(Array(view.outgoingEdges(of: 1)).isEmpty)
        }.value
        cancel = false
        #expect(Array(view.outgoingEdges(of: 1)) == [5, 4, 3, 1])
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(input.opened == [1, 0, 2])
    }

    @Test func aVertexFilterKeepsKnownPairsLazy() {
        let input = Roads(255)
        let view = input.induced(by: [1, 0, 2]).filterVertices { $0 != 2 }
        #expect(view.exposesBothIncidences)
        var edges = view.edges().makeIterator()
        #expect(input.opened.isEmpty)
        #expect(edges.next() == 1)
        #expect(input.opened == [1])
    }

    @Test func removingTheSplitPairWithAVertexFilterRestoresSymmetry() {
        let input = Roads(127)
        let view = input.induced(by: [1, 0, 2]).filterVertices { $0 != 2 }
        #expect(view.exposesBothIncidences)
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(view.edgeCount == 3)
        #expect(input.opened == [1, 0])
    }

    @Test func aFilterCanSplitAPairAfterTheVertexListingWasConsumed() {
        let roads = Roads(255)
        let filtered = roads.filterEdges { $0 != 7 }
        let view = filtered.induced(by: [1, 0, 2])
        #expect(Array(view.edges()) == [1, 3, 4, 5, 6, 0, 2])
        #expect(roads.opened == [1, 0, 2])
    }

    @Test(arguments: [127, 255])
    func cancellingAnIdentityDoesNotPublishAnEdge(mask: Int) async {
        await Task {
            let roads = Roads(mask)
            var seen: [Int] = []
            roads.onIdentity = { edge in
                seen.append(edge)
                withUnsafeCurrentTask { $0?.cancel() }
            }
            _ = try? roads.withTaskCancellation { graph in
                let view = graph.induced(by: [1, 0, 2])
                #expect(Array(view.edges()).isEmpty)
            }
            #expect(seen == [1])
            #expect(roads.opened == [1])
        }.value
    }

    @MainActor
    @Test(arguments: 0 ... 7)
    func interruptedSetupCannotPublishAPrefixInAnotherTask(stop: Int) async throws {
        let roads = Roads(127)
        let view = try roads.withTaskCancellation { $0.induced(by: [1, 0, 2]) }
        var iterator: InducedSubgraph<CancellableGraphView<Roads>>.Edges.Iterator?
        var calls = 0
        roads.onIdentity = { _ in
            calls += 1
            if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }
        await Task { @MainActor in
            if stop == 0 { withUnsafeCurrentTask { $0?.cancel() } }
            iterator = view.edges().makeIterator()
        }.value
        var saved = try #require(iterator)
        #expect(saved.next() == nil)
        #expect(calls == stop)
    }

    @Test func aFilteredSymmetryQueryLeavesRowsForTheListing() {
        let roads = Roads(255)
        let view = roads.filterEdges { $0 != 7 }.induced(by: [1, 0, 2])
        #expect(!view.exposesBothIncidences)
        #expect(Array(view.edges()) == [1, 3, 4, 5, 6, 0, 2])
        #expect(Array(view.outgoingEdges(of: 1)) == [1, 3, 4, 5, 6])
        #expect(roads.opened == [1, 0, 2])
    }

    @Test func aNarrowerSelectionRestoresParallelPairsAndALoop() {
        let roads = Roads(255)
        let filtered = roads.filterEdges { $0 != 7 }
        let view = filtered.induced(by: [0, 1, 2]).induced(by: [1, 0])
        #expect(view.exposesBothIncidences)
        #expect(Array(view.edges()) == [1, 3, 4])
        #expect(roads.opened == [1, 0])
    }

    @Test func restoredPairsPreserveRepeatedEdgeValues() {
        let graph = InlineGraph(edges: [(0, 1), (0, 1), (1, 1), (1, 2)])
        let roads = graph.indexingIncomingEdges().undirected().filterEdges { !$0.flipped || $0.base.destination != 2 }
        let mixed = roads.induced(by: [1, 0, 2])
        #expect(mixed.edgeCount == 7)
        let paired = mixed.induced(by: [1, 0])
        let edges = Array(paired.edges())
        #expect(edges.map(\.base.source) == [1, 0, 0])
        #expect(edges.map(\.flipped) == [false, true, true])
    }

    @Test func pairedRowsRemainLazy() {
        let roads = Roads(255)
        let view = roads.induced(by: [1, 0, 2])
        var edges = view.edges().makeIterator()
        #expect(roads.opened.isEmpty)
        #expect(edges.next() == 1)
        #expect(roads.opened == [1])
    }

    @Test func aCachedRestrictionSkipsExcludedQueriesBeforeTheBasePredicate() {
        var checked: [Int] = []
        let graph = InlineGraph(edges: [(0, 1), (0, 2)]).indexingIncomingEdges().undirected().filterVertices {
            checked.append($0)
            return true
        }.induced(by: [0, 1])
        checked.removeAll()
        let cached = graph.memoized()
        #expect(cached.edge(from: 0, to: 2) == nil)
        #expect(cached.edge(from: 2, to: 1) == nil)
        #expect(cached.outgoingEdges(of: 2).isEmpty)
        #expect(cached.incomingEdges(of: 2).isEmpty)
        #expect(graph.orderingOutgoingEdges { _, _ in false }.memoized().outgoingEdges(of: 2).isEmpty)
        #expect(checked.isEmpty)
    }

    @Test(arguments: [false, true])
    func aCachedRestrictionChecksEachOrientationOnce(sorted: Bool) {
        typealias Roads = UndirectedGraphView<IncomingEdgeIndex<InlineGraph<Int, SimpleEdge<Int>>>>
        let graph: Roads = InlineGraph(vertices: 0 ..< 3) { vertex in
            vertex == 0 ? [1, 2] : (vertex == 1 ? [0] : [])
        }.indexingIncomingEdges().undirected()
        var checked: [Bool] = []
        let selected = graph.filterEdges { edge in
            checked.append(edge.flipped)
            return true
        }.induced(by: [1, 0])

        func exercise<G: BidirectionalGraph>(_ view: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Roads.EdgeDescriptor {
            let saved = view.memoized()
            #expect(saved.outgoingEdges(of: 0).map(\.flipped) == (sorted ? [true, false] : [false, true]))
            #expect(checked == [false, false, true])
            checked.removeAll()
            #expect(saved.incomingEdges(of: 0).map(\.flipped) == [true, false])
            #expect(checked == [true, true, false])
            checked.removeAll()
            #expect(saved.outDegree(of: 0) == 2)
            #expect(saved.inDegree(of: 0) == 2)
            #expect(checked.isEmpty)
        }
        if sorted {
            exercise(selected.orderingOutgoingEdges { $0.flipped && !$1.flipped })
        } else {
            exercise(selected)
        }
    }
}

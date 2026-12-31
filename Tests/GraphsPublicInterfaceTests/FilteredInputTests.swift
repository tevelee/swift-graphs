import Graphs
import Testing

struct FilteredInputTests {
    private final class Roads: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let listing = AnyIterator((0 ..< 4).makeIterator())
        let rows = [[0], [1, 2], [3], []].map { AnyIterator($0.makeIterator()) }
        var listings = 0
        var opened: [Int] = []

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return listing
        }

        var vertexCount: Int { 4 }
        func edges() -> [Int] { [0, 2] }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            opened.append(vertex)
            return rows[vertex]
        }

        func outDegree(of vertex: Int) -> Int { [1, 2, 1, 0][vertex] }
        func source(of edge: Int) -> Int? { (edge + 1) / 2 }
        func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
    }

    @Test func selectingWholeLinksKeepsTheIndependentEdgeListLazy() {
        let input = Roads()
        let view = input.retainingEdges([0])
        #expect(input.opened == [1])
        #expect(Array(view.edges()) == [0])
        #expect(view.edgeCount == 1)
        #expect(input.opened == [1])
        #expect(view.edge(from: 1, to: 0) == 1)
        #expect(Array(view.outgoingEdges(of: 1)) == [1])
        #expect(Array(view.outgoingEdges(of: 0)) == [0])
        #expect(input.opened == [1, 0])
        #expect(input.listings == 0)
    }

    @Test func symmetryKeepsTheOriginalInputsForEveryOrientationMask() {
        for mask in 0 ..< 16 {
            let roads = Roads()
            let view = roads.filterEdges { mask & (1 << $0) != 0 }
            let kept = (0 ..< 4).filter { mask & (1 << $0) != 0 }
            let paired = kept.allSatisfy { kept.contains($0 ^ 1) }
            #expect(roads.listings == 0 && roads.opened.isEmpty)
            #expect(view.exposesBothIncidences == paired)
            #expect(Array(view.vertices()) == [0, 1, 2, 3])
            #expect(Array(view.edges()) == (paired ? kept.filter { $0.isMultiple(of: 2) } : kept))
            #expect(view.vertices().flatMap { view.outgoingEdges(of: $0) } == kept)
            #expect(roads.listings == 1)
            #expect(roads.opened == [0, 1, 2, 3])
        }
    }

    @Test func chainedFiltersReevaluateVisibilityOnTheSameInputs() {
        let roads = Roads()
        let view = roads.filterEdges { _ in true }
        #expect(view.exposesBothIncidences)
        let cut = view.filterVertices { $0 != 2 }.filterEdges { $0 != 0 }
        #expect(!cut.exposesBothIncidences)
        #expect(Array(cut.vertices()) == [0, 1, 3])
        #expect(Array(cut.edges()) == [1])
        #expect(Array(view.outgoingEdges(of: 1)) == [1, 2])
        #expect(roads.listings == 1)
        #expect(roads.opened == [0, 1, 2, 3])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func reverseRouteUsesBothOriginalIncidenceCosts() {
            let roads = Roads()
            let costs = [7, -2, 5, 1]
            let paths = roads.filterEdges { _ in true }.shortestPaths(from: 2, using: .bellmanFord(weight: .edge { costs[$0] }))
            #expect(paths.distance(to: 0) == .finite(-1))
            #expect(roads.listings == 1)
            #expect(roads.opened == [0, 1, 2, 3])
        }
    #endif

    private struct Rows: VertexListGraph, BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let listing = AnyIterator([0, 1].makeIterator())
        let loop: Bool
        var vertexCount: Int { 2 }
        func vertices() -> AnyIterator<Int> { listing }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0] : [] }
        func incomingEdges(of vertex: Int) -> [Int] { vertex == destination(of: 0) ? [0] : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { loop ? 0 : 1 }
    }

    @Test(arguments: [true, false])
    func checkingSymmetryKeepsTheListingForAnUndirectedView(paired: Bool) {
        let view = Rows(loop: false).undirected().filterEdges { paired || $0.flipped }
        let repeated = view.undirected()
        #expect(Array(repeated.vertices()) == [0, 1])
        #expect(repeated.outDegree(of: 0) == 1)
        #expect(repeated.outDegree(of: 1) == 1)
        #expect(view.exposesBothIncidences == paired)
        #expect(view.outDegree(of: 0) == (paired ? 1 : 0))
        #expect(view.outDegree(of: 1) == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func traversalKeepsTheRootsAfterCheckingSymmetry() {
            func view(loop: Bool = false) -> FilteredGraphView<UndirectedGraphView<Rows>> {
                Rows(loop: loop).undirected().filterEdges { _ in true }
            }

            #expect(!view(loop: true).isBipartite(using: .dfs()))
            #expect(view().connectedComponents(using: .dfs()).components == [[0, 1]])
            #expect(view().articulationPoints(using: .tarjan()).bridges.count == 1)
        }
    #endif
}

extension FilteredInputTests {
    private final class Arcs: BidirectionalGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var listings = 0
        let listing = AnyIterator([0, 1].makeIterator())
        func edges() -> AnyIterator<Int> {
            listings += 1
            return listing
        }
        var edgeCount: Int { 2 }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0, 1] : [] }
        func incomingEdges(of vertex: Int) -> [Int] { vertex == 1 ? [0, 1] : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }

    @Test func pairedEdgeListKeepsRepresentativesAcrossEverySplit() {
        for mask in 0 ..< 16 {
            let arcs = Arcs()
            typealias Edge = UndirectedGraphView<Arcs>.EdgeDescriptor
            func index(_ edge: Edge) -> Int { 2 * edge.base + (edge.flipped ? 1 : 0) }
            let view = arcs.undirected().filterEdges { mask & (1 << index($0)) != 0 }
            let kept = (0 ..< 4).filter { mask & (1 << $0) != 0 }
            let paired = kept.allSatisfy { kept.contains($0 ^ 1) }
            let listed = paired ? kept.filter { $0.isMultiple(of: 2) } : kept
            #expect(view.exposesBothIncidences == paired)
            #expect(view.edges().map(index).sorted() == listed)
            #expect(view.edgeCount == listed.count)
            #expect(arcs.listings == 1)
        }
    }

    private struct Links: UndirectedIncidenceGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let roads = Roads()
        let listing = AnyIterator([0, 2].makeIterator())
        func edges() -> AnyIterator<Int> { listing }
        var edgeCount: Int { 2 }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { roads.outgoingEdges(of: vertex) }
        func outDegree(of vertex: Int) -> Int { roads.outDegree(of: vertex) }
        func source(of edge: Int) -> Int? { roads.source(of: edge) }
        func destination(of edge: Int) -> Int? { roads.destination(of: edge) }
        var inspect: (Int) -> Void = { _ in }
        func edgeIdentity(of edge: Int) -> Int {
            inspect(edge)
            return roads.edgeIdentity(of: edge)
        }
    }

    @Test(arguments: [0, 1])
    func cancellingAnIdentityStopsTheSymmetryCheck(cancelAt: Int) async {
        await Task {
            var inspected: [Int] = []
            let links = Links { edge in
                inspected.append(edge)
                if edge == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
            }
            let result: Void? = try? links.withTaskCancellation { graph in
                let view = graph.filterEdges { _ in true }
                #expect(!view.exposesBothIncidences)
                #expect(Array(view.edges()).isEmpty)
            }
            #expect(result == nil)
            #expect(inspected == (cancelAt == 0 ? [0] : [0, 1]))
            #expect(links.roads.opened == (cancelAt == 0 ? [] : [1]))
        }.value
    }

    @Test func ordinarySymmetryChecksFinishInCancelledTasks() async {
        await Task {
            let links = Links()
            let view = links.filterEdges { _ in true }
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(view.exposesBothIncidences)
            #expect(Array(view.edges()) == [0, 2])
            #expect(links.roads.opened == [1, 2])
        }.value
    }

    @Test func edgeOnlyGraphKeepsTheOppositeRowsForTraversal() {
        let links = Links()
        let reverse = links.filterEdges { !$0.isMultiple(of: 2) }
        #expect(!reverse.exposesBothIncidences)
        #expect(Array(reverse.edges()).sorted() == [1, 3])
        #expect(Array(reverse.outgoingEdges(of: 1)) == [1])
        #expect(Array(reverse.outgoingEdges(of: 2)) == [3])
        #expect(links.roads.opened == [1, 2])
    }
}

extension FilteredInputTests {
    private struct ListedArcs: VertexListGraph, BidirectionalGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let arcs = Arcs()
        func vertices() -> Range<Int> { 0 ..< 2 }
        func edges() -> AnyIterator<Int> { arcs.edges() }
        var edgeCount: Int { 2 }
        func outgoingEdges(of vertex: Int) -> [Int] { arcs.outgoingEdges(of: vertex) }
        func incomingEdges(of vertex: Int) -> [Int] { arcs.incomingEdges(of: vertex) }
        func source(of edge: Int) -> Int? { arcs.source(of: edge) }
        func destination(of edge: Int) -> Int? { arcs.destination(of: edge) }
    }

    @Test func countingPairedEdgesLeavesTheirRepresentativesAvailable() {
        let graph = ListedArcs()
        let view = graph.undirected().filterEdges { _ in true }
        #expect(view.edgeCount == 2)
        #expect(view.edges().map(\.base) == [0, 1])
        #expect(graph.arcs.listings == 1)
    }
}

extension FilteredInputTests {
    @Test func cancellationStopsRetainedVerticesAndRows() async {
        await Task<Void, Never> {
            #expect(throws: CancellationError.self) {
                try Roads().withTaskCancellation { graph in
                    let view = graph.filterEdges { _ in true }
                    #expect(view.exposesBothIncidences)
                    var roots = view.vertices().makeIterator()
                    var row = view.outgoingEdges(of: 1).makeIterator()
                    #expect(roots.next() == 0)
                    #expect(row.next() == 1)
                    withUnsafeCurrentTask { $0?.cancel() }
                    #expect(roots.next() == nil)
                    #expect(row.next() == nil)
                }
            }
        }.value
    }
}

extension FilteredInputTests {
    final class SinglePass: BidirectionalGraph, VertexListGraph {
        let listing = AnyIterator([0, 1].makeIterator())
        let outgoing = [[0, 1, 3], [2]].map { AnyIterator($0.makeIterator()) }
        let incoming = [[2, 3], [0, 1]].map { AnyIterator($0.makeIterator()) }
        var reads = 0

        func vertices() -> AnyIterator<Int> { listing }
        var vertexCount: Int { 2 }
        func source(of edge: Int) -> Int? { edge == 2 ? 1 : 0 }
        func destination(of edge: Int) -> Int? { edge < 2 ? 1 : 0 }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 3 : 1 }
        func inDegree(of vertex: Int) -> Int { 2 }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            reads += 1
            return outgoing[vertex]
        }

        func incomingEdges(of vertex: Int) -> AnyIterator<Int> {
            reads += 1
            return incoming[vertex]
        }
    }

    private typealias Step = UndirectedGraphView<SinglePass>.EdgeDescriptor
    private func index(_ step: Step) -> Int { 2 * step.base + (step.flipped ? 1 : 0) }

    @Test func symmetryKeepsBothRowOrdersAcrossEveryOrientationMask() {
        // Two parallel edges, a reciprocal edge and a loop. The low bit denotes reversal.
        let rows = [[0, 2, 6, 5, 7], [4, 1, 3]]
        for mask in 0 ..< 256 {
            let input = SinglePass()
            func keep(_ i: Int) -> Bool { mask & (1 << i) != 0 }
            let view = input.undirected().filterEdges { keep(index($0)) }
            let symmetric = (0 ..< 4).allSatisfy { keep(2 * $0) == keep(2 * $0 + 1) }
            #expect(view.exposesBothIncidences == symmetric)
            for vertex in rows.indices {
                let expected = rows[vertex].map { $0 ^ 1 }.filter(keep)
                #expect(view.incomingEdges(of: vertex).map(index) == expected, "mask \(mask)")
                #expect(view.inDegree(of: vertex) == expected.count)
                #expect(view.outgoingEdges(of: vertex).map(index) == rows[vertex].filter(keep))
                for target in rows.indices {
                    let first = rows[vertex].first { keep($0) && rows[target].contains($0 ^ 1) }
                    #expect(view.edge(from: vertex, to: target).map(index) == first, "mask \(mask)")
                }
            }
            #expect(input.reads == 4)

        }
    }

    @Test func wrappedRowsRetainIncomingOrderAndApplyChainedPredicates() {
        let input = SinglePass()
        let cached = input.undirected().memoized()
        #expect(cached.outgoingEdges(of: 0).count == 5)
        let view = cached.reversed().filterEdges { _ in true }
        #expect(view.exposesBothIncidences)
        let cut = view.filterEdges { !$0.flipped }
        #expect(cut.incomingEdges(of: 0).map(index) == [0, 2, 6])
        #expect(view.incomingEdges(of: 0).map(index) == [0, 2, 6, 5, 7])
        #expect(input.reads == 4)

        let ordered = SinglePass().undirected().orderingOutgoingEdges { index($0) > index($1) }.filterEdges { _ in true }
        #expect(ordered.exposesBothIncidences)
        #expect(ordered.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(ordered.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
    }

    @Test func splitPairsSupplyBothRowsOfASecondUndirectedView() {
        for flipped in [false, true] {
            let input = SinglePass()
            let filtered = input.undirected().filterEdges { $0.flipped == flipped }
            #expect(!filtered.exposesBothIncidences)
            let graph = filtered.undirected()
            for vertex in [0, 1] {
                let expected = vertex == 0 ? [0, 1, 2, 3, 3] : [0, 1, 2]
                #expect(graph.incomingEdges(of: vertex).map(\.base.base).sorted() == expected)
                #expect(graph.outgoingEdges(of: vertex).map(\.base.base).sorted() == expected)
            }
            #expect(input.reads == 4)
        }
    }

    @Test func cancellationStopsRowCaptureDuringOrdering() async {
        await Task<Void, Never> {
            #expect(throws: CancellationError.self) {
                var comparisons = 0
                let graph = SinglePass().undirected().orderingOutgoingEdges {
                    comparisons += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                    return index($0) < index($1)
                }
                try graph.withTaskCancellation { base in
                    let view = base.filterEdges { _ in true }
                    _ = view.exposesBothIncidences
                    #expect(comparisons == 1)
                    #expect(Array(view.incomingEdges(of: 0)).isEmpty)
                }
            }
        }.value
    }

    @Test func incomingRowsRequestedBeforeSymmetryUseTheSameInputs() {
        let view = SinglePass().undirected().filterEdges { _ in true }
        let incoming = view.incomingEdges(of: 0)
        #expect(view.exposesBothIncidences)
        #expect(incoming.map(index) == [1, 3, 7, 4, 6])
    }

    @Test func symmetryPreservesSelectionsAndInnerOrientationFilters() {
        let induced = SinglePass().undirected().induced(by: [0]).filterEdges { _ in true }
        #expect(induced.exposesBothIncidences)
        #expect(induced.incomingEdges(of: 0).map(index) == [7, 6])
        let reversed = SinglePass().undirected().filterEdges { !$0.flipped }.reversed().filterEdges { _ in true }
        #expect(!reversed.exposesBothIncidences)
        #expect(reversed.incomingEdges(of: 0).map(index) == [0, 2, 6])
    }

    @Test func cancellationInAnIncomingPredicateSuppressesTheStep() async {
        await Task<Void, Never> {
            #expect(throws: CancellationError.self) {
                try SinglePass().undirected().withTaskCancellation { graph in
                    let view = graph.filterEdges { _ in true }
                    #expect(view.exposesBothIncidences)
                    let cut = view.filterEdges { _ in
                        withUnsafeCurrentTask { $0?.cancel() }
                        return true
                    }
                    #expect(Array(cut.incomingEdges(of: 0)).isEmpty)
                }
            }
        }.value
    }

    @Test func incomingReplayStopsOnCancellation() async {
        await Task<Void, Never> {
            #expect(throws: CancellationError.self) {
                try SinglePass().undirected().withTaskCancellation { graph in
                    var calls = 0
                    let view = graph.filterEdges { _ in
                        calls += 1
                        return true
                    }
                    #expect(view.exposesBothIncidences)
                    calls = 0
                    var row = view.incomingEdges(of: 0).makeIterator()
                    #expect(row.next().map(index) == 1)
                    withUnsafeCurrentTask { $0?.cancel() }
                    #expect(row.next() == nil)
                    #expect(calls == 1)
                }
            }
        }.value
    }
}

extension FilteredInputTests {
    @Test(arguments: [false, true])
    func cancellingVertexPredicateDiscardsItsMatch(retained: Bool) async {
        await Task {
            let roads = Roads()
            var calls: [Int] = []
            let result: Void? = try? roads.withTaskCancellation { graph in
                let base = graph.filterEdges { _ in true }
                if retained { #expect(base.exposesBothIncidences) }
                let view = base.filterVertices { vertex in
                    calls.append(vertex)
                    if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                #expect(Array(view.vertices()) == [0])
            }
            #expect(result == nil)
            #expect(calls == [0, 1])
            #expect(roads.listings == 1)
        }.value
    }

    @Test func cancelledRowsSkipSourceAndTargetPredicates() async {
        await Task {
            let roads = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges()
            var calls: [Int] = []
            let result: Void? = try? roads.withTaskCancellation { graph in
                let filtered = graph.filterVertices { vertex in
                    calls.append(vertex)
                    return true
                }
                #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                    let expanded = filtered.expanded(initialState: 0) { state, _ in state + 1 }
                #endif
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(Array(filtered.incomingEdges(of: 1)).isEmpty)
                #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                    #expect(Array(expanded.outgoingEdges(of: expanded.start(at: 0))).isEmpty)
                #endif
            }
            #expect(result == nil)
            #expect(calls.isEmpty)
        }.value
    }

    @Test func ordinaryVertexFiltersStillRunInCancelledTasks() async {
        await Task {
            let roads = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges()
            let filtered = roads.filterVertices { _ in true }
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(Array(filtered.vertices()) == [0, 1])
            #expect(filtered.outDegree(of: 0) == 1)
            #expect(filtered.inDegree(of: 1) == 1)
        }.value
    }
}

extension FilteredInputTests {
    @Test(arguments: [false, true], [nil, 1] as [Int?])
    func memoizedRowsRecoverEitherOrientation(incomingFirst: Bool, capacity: Int?) {
        let input = SinglePass()
        let base = input.undirected()
        let graph = capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        let copy = graph
        let expected = [0, 2, 6, 5, 7]
        let opposite = expected.map { $0 ^ 1 }
        if incomingFirst {
            #expect(graph.incomingEdges(of: 0).map(index) == opposite)
            #expect(copy.outgoingEdges(of: 0).map(index) == expected)
        } else {
            #expect(graph.outgoingEdges(of: 0).map(index) == expected)
            #expect(copy.incomingEdges(of: 0).map(index) == opposite)
        }
        #expect(graph.outDegree(of: 0) == 5)
        #expect(graph.inDegree(of: 0) == 5)
        #expect(input.reads == 2)
    }

    @Test(arguments: [false, true])
    func memoizingAfterOrderingSortsOnlyTheOutgoingRow(incomingFirst: Bool) {
        let input = SinglePass()
        var comparisons = 0
        let graph = input.undirected().orderingOutgoingEdges { left, right in
            comparisons += 1
            return index(left) > index(right)
        }.memoized(capacity: 1)
        if incomingFirst {
            #expect(graph.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
            #expect(comparisons == 0)
        }
        #expect(graph.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        let first = comparisons
        #expect(first > 0)
        #expect(graph.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(graph.outDegree(of: 0) == 5)
        #expect(comparisons == first)
        #expect(input.reads == 2)
    }

    @Test(arguments: [false, true])
    func memoizingAfterFilteringChecksEachDirectionOnDemand(incomingFirst: Bool) {
        let input = SinglePass()
        var checked: [Int] = []
        let graph = input.undirected().filterEdges { edge in
            checked.append(index(edge))
            return edge.flipped
        }.memoized()
        if incomingFirst {
            #expect(graph.incomingEdges(of: 0).map(index) == [1, 3, 7])
            #expect(checked == [1, 3, 7, 4, 6])
        } else {
            #expect(graph.outgoingEdges(of: 0).map(index) == [5, 7])
            #expect(checked == [0, 2, 6, 5, 7])
        }
        #expect(graph.incomingEdges(of: 0).map(index) == [1, 3, 7])
        #expect(graph.outgoingEdges(of: 0).map(index) == [5, 7])
        #expect(checked.count == 10)
        #expect(input.reads == 2)
    }

    @Test func memoizingAfterFilteringDoesNotDrainTheRowBeforeTheFirstPredicate() async {
        await Task {
            let input = SinglePass()
            let result: Void? = try? input.undirected().withTaskCancellation { base in
                let graph = base.filterEdges { _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return true
                }.memoized()
                #expect(graph.outgoingEdges(of: 0).isEmpty)
            }
            #expect(result == nil)
            #expect(input.reads == 1)
        }.value
    }

    @Test func aLaterCancellableFilterStopsTheDeferredSort() async {
        await Task {
            let input = SinglePass()
            var comparisons = 0
            let cached = input.undirected().orderingOutgoingEdges { left, right in
                comparisons += 1
                withUnsafeCurrentTask { $0?.cancel() }
                return index(left) > index(right)
            }.memoized()
            #expect(cached.inDegree(of: 0) == 5)
            let result: Void? = try? cached.withTaskCancellation { graph in
                _ = graph.filterEdges { _ in true }.exposesBothIncidences
            }
            #expect(result == nil)
            #expect(comparisons == 1)
            #expect(input.reads == 2)
        }.value
    }

    @Test func aLaterFilterSharesTheUnsortedInputAfterEviction() {
        let input = SinglePass()
        let cached = input.undirected().orderingOutgoingEdges { index($0) > index($1) }.memoized(capacity: 1)
        #expect(cached.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        let view = cached.filterEdges { _ in true }
        #expect(view.exposesBothIncidences)
        #expect(view.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(view.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(input.reads == 4)
    }

    @Test func memoizedRowsPreserveDirectionalChoices() {
        let input = SinglePass()
        let ordered = input.undirected().memoized().orderingOutgoingEdges { index($0) > index($1) }.memoized()
        #expect(ordered.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(ordered.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(input.reads == 2)

        let split = SinglePass().undirected().memoized().filterEdges { !$0.flipped }.memoized()
        #expect(split.incomingEdges(of: 0).map(index) == [4, 6])
        #expect(split.outgoingEdges(of: 0).map(index) == [0, 2, 6])
    }

    @Test func memoizedOppositeSurvivesReversalAndCancellationWrapping() throws {
        let input = SinglePass()
        try input.undirected().reversed().withTaskCancellation { base in
            let graph = base.memoized(capacity: 1)
            #expect(graph.outgoingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
            #expect(graph.incomingEdges(of: 0).map(index) == [0, 2, 6, 5, 7])
            #expect(input.reads == 2)
        }
    }
}

extension FilteredInputTests {
    @Test(arguments: [false, true])
    func memoizedCompositionsPreserveTheOrderInEachDirection(incomingFirst: Bool) throws {
        func check<G: BidirectionalGraph>(_ graph: G, outgoing: [Int], incoming: [Int]) where G.VertexDescriptor == Int, G.EdgeDescriptor == Step {
            let cached = graph.memoized(capacity: 1)
            if incomingFirst {
                #expect(cached.incomingEdges(of: 0).map(index) == incoming)
            } else {
                #expect(cached.outgoingEdges(of: 0).map(index) == outgoing)
            }
            #expect(cached.incomingEdges(of: 0).map(index) == incoming)
            #expect(cached.outgoingEdges(of: 0).map(index) == outgoing)
        }

        let split = SinglePass()
        let filtered = split.undirected().filterEdges { $0.flipped }
        check(filtered.orderingOutgoingEdges { index($0) > index($1) }, outgoing: [7, 5], incoming: [1, 3, 7])
        #expect(split.reads == 2)

        let sorted = SinglePass()
        let ordered = sorted.undirected().orderingOutgoingEdges { index($0) > index($1) }
        check(ordered.filterEdges { $0.flipped }, outgoing: [7, 5], incoming: [1, 3, 7])
        #expect(sorted.reads == 2)

        let reversed = SinglePass()
        let view = reversed.undirected().orderingOutgoingEdges { index($0) > index($1) }.reversed()
        try view.withTaskCancellation { graph in
            check(graph, outgoing: [1, 3, 7, 4, 6], incoming: [7, 6, 5, 2, 0])
        }
        #expect(reversed.reads == 2)
    }
}

extension FilteredInputTests {
    enum Fee: EdgeProperty { static let defaultValue = 0 }

    @Test func inducedRowsDoNotReadPropertiesOrExcludedVertices() {
        let input = SinglePass()
        var calls = 0
        let priced = input.undirected()
            .induced(by: [0])
            .withEdgeProperty(for: Fee.self) { _, _ in
                calls += 1
                return 5
            }.memoized()
        #expect(priced.incomingEdges(of: 1).isEmpty)
        #expect(priced.outgoingEdges(of: 1).isEmpty)
        #expect(input.reads == 0)
        #expect(priced.outgoingEdges(of: 0).map(index) == [6, 7])
        #expect(priced.incomingEdges(of: 0).map(index) == [7, 6])
        #expect(input.reads == 2)
        #expect(calls == 0)
    }

    @Test func anOuterCacheRetainsThePendingDirectionAfterInnerEviction() {
        let input = SinglePass()
        let inner = input.undirected().filterEdges { $0.flipped }.memoized(capacity: 1)
        let outer = inner.orderingOutgoingEdges { index($0) > index($1) }.memoized()
        #expect(outer.incomingEdges(of: 0).map(index) == [1, 3, 7])
        #expect(inner.outgoingEdges(of: 1).map(index) == [1, 3])
        #expect(outer.outgoingEdges(of: 0).map(index) == [7, 5])
        #expect(inner.outgoingEdges(of: 0).map(index) == [5, 7])
        #expect(input.reads == 4)
    }

    @Test func cancellationOutsideAFilterStopsAtTheFirstRejectedIncidence() async {
        await Task {
            let input = SinglePass()
            var calls = 0
            let filtered = input.undirected().filterEdges { _ in
                calls += 1
                withUnsafeCurrentTask { $0?.cancel() }
                return false
            }
            let result: Void? = try? filtered.reversed().withTaskCancellation { graph in
                #expect(graph.memoized().outgoingEdges(of: 0).isEmpty)
            }
            #expect(result == nil)
            #expect(calls == 1)
            #expect(input.reads == 1)
        }.value
    }
}

extension FilteredInputTests {
    @Test func selectedRowsSurviveReversalAndMemoization() {
        let input = SinglePass()
        let links = input.undirected().reversed()
        let selected = links.retainingEdges([Step(base: 3, flipped: true), Step(base: 0, flipped: false)]).memoized()
        #expect(input.reads == 0)
        #expect(selected.outgoingEdges(of: 0).map(index) == [1, 7, 6])
        #expect(selected.incomingEdges(of: 0).map(index) == [0, 6, 7])
        #expect(input.reads == 2)
    }

    @Test func selectingOrientedEdgesLeavesTheSourceRowsForTraversal() {
        let input = SinglePass()
        let links = input.undirected()
        let selected = links.retainingEdges([Step(base: 3, flipped: true), Step(base: 0, flipped: false)])
        #expect(input.reads == 0)
        #expect(selected.outgoingEdges(of: 0).map(index) == [0, 6, 7])
        #expect(selected.outgoingEdges(of: 1).map(index) == [1])
        #expect(input.reads == 4)
    }
}

extension FilteredInputTests {
    @Test(arguments: [false, true])
    func nestedMemoizedRowsAgreeWithEveryOrientationMask(incomingFirst: Bool) {
        // Original rows of vertex zero. The low bit records the orientation.
        let outgoing = [0, 2, 6, 5, 7]
        let incoming = [1, 3, 7, 4, 6]
        for mask in 0 ..< 256 {
            let input = SinglePass()
            let keep: (Int) -> Bool = { mask & (1 << $0) != 0 }
            let view = input.undirected()
                .filterEdges { keep(index($0)) }
                .orderingOutgoingEdges { index($0) > index($1) }
                .reversed()
                .filterEdges { $0.base != 1 }
                .memoized(capacity: 1)
            let visible: (Int) -> Bool = { keep($0) && $0 / 2 != 1 }
            let expectedOut = incoming.filter(visible)
            let expectedIn = outgoing.filter(visible).sorted(by: >)
            if incomingFirst { #expect(view.incomingEdges(of: 0).map(index) == expectedIn, "mask \(mask)") }
            #expect(view.outgoingEdges(of: 0).map(index) == expectedOut, "mask \(mask)")
            #expect(view.incomingEdges(of: 0).map(index) == expectedIn, "mask \(mask)")
            #expect(input.reads == 2, "mask \(mask)")
        }
    }
}

extension FilteredInputTests {
    @MainActor
    @Test func aCancellableFirstReadDoesNotMakeTheNextQueryCancellable() async throws {
        let input = SinglePass()
        let inner = input.undirected().orderingOutgoingEdges { index($0) > index($1) }.memoized()
        let outer = inner.reversed().memoized()
        try outer.withTaskCancellation { graph in
            #expect(graph.filterEdges { _ in true }.exposesBothIncidences)
        }
        #expect(input.reads == 4)
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(outer.incomingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        }.value
        #expect(outer.inDegree(of: 0) == 5)
        #expect(input.reads == 4)
    }

    @MainActor
    @Test func aCancellableSecondReadStopsTheInnerSortAndAllowsRetry() async {
        let input = SinglePass()
        var comparisons = 0
        let inner = input.undirected().orderingOutgoingEdges { left, right in
            comparisons += 1
            if comparisons == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            return index(left) > index(right)
        }.memoized()
        let outer = inner.reversed().memoized()
        #expect(outer.outDegree(of: 0) == 5)
        #expect(comparisons == 0)
        await Task { @MainActor in
            let result: Void? = try? outer.withTaskCancellation { graph in
                _ = graph.reversed().filterEdges { _ in true }.exposesBothIncidences
            }
            #expect(result == nil)
        }.value
        #expect(comparisons == 1)
        let interrupted = comparisons
        #expect(outer.incomingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(comparisons > interrupted)
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @MainActor
    @Test func aCancellableSymmetryCheckLeavesOrdinaryFilterCopiesUsable() async throws {
        let input = SinglePass()
        let filtered = input.undirected().filterEdges { _ in true }
        let copy = filtered
        try filtered.withTaskCancellation { graph in
            #expect(graph.filterEdges { _ in true }.exposesBothIncidences)
        }
        #expect(input.reads == 4)
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(copy.outgoingEdges(of: 0).map(index) == [0, 2, 6, 5, 7])
            #expect(copy.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        }.value
        #expect(input.reads == 4)
    }
}

extension FilteredInputTests {
    @MainActor
    @Test func anInterruptedOuterFilterDoesNotPublishAPartialInnerRow() async {
        let input = SinglePass()
        var calls = 0
        let inner = input.undirected().orderingOutgoingEdges { index($0) > index($1) }.filterEdges { _ in
            calls += 1
            if calls == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }
        await Task { @MainActor in
            let result: Void? = try? inner.withTaskCancellation { graph in
                _ = graph.filterEdges { _ in true }.exposesBothIncidences
            }
            #expect(result == nil)
        }.value
        #expect(calls == 2)
        #expect(inner.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(inner.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @Test func nestedEdgeFiltersCheckEachVisibleIncidenceOncePerDirection() throws {
        let input = SinglePass()
        var checked: [Int] = []
        let inner = input.undirected()
            .orderingOutgoingEdges { index($0) > index($1) }
            .filterEdges { edge in
                checked.append(index(edge))
                return edge.base != 1
            }
        try inner.withTaskCancellation { graph in
            let outer = graph.filterEdges { $0.base != 2 }
            #expect(outer.exposesBothIncidences)
            #expect(checked.sorted() == Array(0 ..< 8))
            checked.removeAll()
            #expect(outer.incomingEdges(of: 0).map(index) == [1, 7, 6])
            #expect(checked == [1, 3, 7, 4, 6])
            #expect(outer.outgoingEdges(of: 0).map(index) == [7, 6, 0])
            #expect(input.reads == 4)
            #expect(outer.destination(of: Step(base: 1, flipped: false)) == nil)
        }
    }
}

extension FilteredInputTests {
    @Test(arguments: [true, false])
    func vertexRulesAddedAfterEdgeFiltersStillCheckBothEnds(combined: Bool) throws {
        let input = SinglePass()
        let inner = input.undirected().filterEdges { $0.base != 1 }
        try inner.withTaskCancellation { graph in
            let edges = graph.filterEdges { $0.base != 2 }
            let restricted = combined ? edges.filtered(includeVertex: { $0 == 0 }, includeEdge: nil) : edges.filterVertices { $0 == 0 }
            #expect(restricted.outDegree(of: 1) == 0)
            #expect(restricted.inDegree(of: 1) == 0)
            #expect(input.reads == 0)
            #expect(restricted.exposesBothIncidences)
            #expect(restricted.outgoingEdges(of: 0).map(index) == [6, 7])
            #expect(restricted.incomingEdges(of: 0).map(index) == [7, 6])
            #expect(restricted.destination(of: Step(base: 0, flipped: false)) == nil)
        }
    }

    @Test(arguments: [false, true])
    func cancellationInsideTheOuterEdgeRuleDiscardsItsMatch(incoming: Bool) async {
        await Task {
            let input = SinglePass()
            let inner = input.undirected().filterEdges { _ in true }
            var calls = 0
            let result: Void? = try? inner.withTaskCancellation { graph in
                let outer = graph.filterEdges { _ in
                    calls += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                    return true
                }
                if incoming {
                    #expect(Array(outer.incomingEdges(of: 0)).isEmpty)
                } else {
                    #expect(Array(outer.outgoingEdges(of: 0)).isEmpty)
                }
            }
            #expect(result == nil)
            #expect(calls == 1)
            #expect(input.reads == 1)
        }.value
    }
}

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true], 1 ... 5)
    func cancellingTheFirstMemoizedPredicateKeepsTheInputForRetry(incoming: Bool, stop: Int) async throws {
        let input = SinglePass()
        var checked: [Int] = []
        let cached = try input.undirected().withTaskCancellation { graph in
            graph.filterEdges { edge in
                checked.append(index(edge))
                if checked.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
                return edge.base != 1
            }.memoized(capacity: 1)
        }
        let copy = cached
        await Task { @MainActor in
            let edges = incoming ? cached.incomingEdges(of: 0) : cached.outgoingEdges(of: 0)
            #expect(edges.isEmpty)
        }.value
        let outgoing = [0, 2, 6, 5, 7]
        let arriving = [1, 3, 7, 4, 6]
        let prefix = Array((incoming ? arriving : outgoing).prefix(stop))
        #expect(checked == prefix)
        #expect(input.reads == (stop <= 3 ? 1 : 2))
        #expect(copy.outgoingEdges(of: 0).map(index) == [0, 6, 5, 7])
        #expect(copy.incomingEdges(of: 0).map(index) == [1, 7, 4, 6])
        #expect(checked == prefix + outgoing + arriving)
        #expect(input.reads == 2)
    }

    @MainActor
    @Test func cancellingTheFirstMemoizedSortKeepsTheUnsortedInput() async {
        let input = SinglePass()
        var comparisons = 0
        let cached = input.undirected().orderingOutgoingEdges { left, right in
            comparisons += 1
            if comparisons == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            return index(left) > index(right)
        }.memoized()
        await Task { @MainActor in
            let result: Void? = try? cached.withTaskCancellation { graph in
                _ = graph.filterEdges { _ in true }.exposesBothIncidences
            }
            #expect(result == nil)
        }.value
        #expect(comparisons == 1)
        #expect(input.reads == 2)
        #expect(cached.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(comparisons == 1)
        #expect(cached.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(comparisons > 1)
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @Test func lookupReplaysTheOrderedRowAndChecksEachCandidateOnce() {
        let input = SinglePass()
        var checked: [Int] = []
        let view = input.undirected().orderingOutgoingEdges { index($0) > index($1) }.filterEdges { edge in
            checked.append(index(edge))
            return edge.base != 2
        }
        let copy = view
        #expect(view.exposesBothIncidences)
        checked.removeAll()
        #expect(copy.edge(from: 0, to: 1).map(index) == 2)
        #expect(checked == [7, 6, 5, 2])
        checked.removeAll()
        #expect(copy.filterEdges { $0.base != 1 }.edge(from: 0, to: 1).map(index) == 0)
        #expect(checked == [7, 6, 5, 2, 0])
        #expect(copy.edge(from: 0, to: 0).map(index) == 7)
        #expect(input.reads == 4)
    }

    @Test func lookupUsesRetainedRowsOnAnUndirectedGraphWithoutAnOppositeMapping() {
        let roads = Roads()
        let view = roads.filterEdges { _ in true }
        #expect(view.exposesBothIncidences)
        #expect(view.edge(from: 1, to: 2) == 2)
        #expect(view.edge(from: 1, to: 0) == 1)
        #expect(view.edge(from: 1, to: 1) == nil)
        #expect(roads.opened == [0, 1, 2, 3])
    }
}

extension FilteredInputTests {
    @Test func aCancelledLookupStopsInsideTheRetainedRow() async {
        await Task {
            let input = SinglePass()
            let finished: Void? = try? input.undirected().withTaskCancellation { graph in
                let view = graph.filterEdges { _ in true }
                #expect(view.exposesBothIncidences)
                var checked: [Int] = []
                let query = view.filterEdges { edge in
                    checked.append(index(edge))
                    if edge.base == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    return edge.base != 0
                }
                #expect(query.edge(from: 0, to: 1) == nil)
                #expect(checked == [0, 2])
                #expect(input.reads == 4)
            }
            #expect(finished == nil)
        }.value
    }
}

extension FilteredInputTests {
    enum FirstRead: CaseIterable, Sendable {
        case lookup, incoming, outgoing
    }

    @Test(arguments: FirstRead.allCases)
    func memoizedLookupUsesTheSortedOutgoingRow(first: FirstRead) {
        let input = SinglePass()
        var comparisons = 0
        let graph = input.undirected().orderingOutgoingEdges { left, right in
            comparisons += 1
            return index(left) > index(right)
        }.memoized(capacity: 1)
        if first == .incoming { #expect(graph.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6]) }
        if first == .outgoing { #expect(graph.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0]) }
        #expect(graph.edge(from: 0, to: 1).map(index) == 5)
        let count = comparisons
        #expect(count > 0)
        #expect(graph.edge(from: 0, to: 0).map(index) == 7)
        #expect(graph.edge(from: 0, to: 2) == nil)
        #expect(graph.outgoingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(graph.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(comparisons == count)
        #expect(input.reads == 2)
    }

    @Test(arguments: FirstRead.allCases)
    func memoizingAReversalPreservesTheOriginalLookupOrder(first: FirstRead) {
        let input = SinglePass()
        let sorted = input.undirected().orderingOutgoingEdges { index($0) > index($1) }
        let graph = sorted.reversed().memoized()
        if first == .incoming { #expect(graph.incomingEdges(of: 0).map(index) == [7, 6, 5, 2, 0]) }
        if first == .outgoing { #expect(graph.outgoingEdges(of: 0).map(index) == [1, 3, 7, 4, 6]) }
        #expect(graph.edge(from: 1, to: 0).map(index) == 5)
        #expect(graph.edge(from: 0, to: 0).map(index) == 7)
        #expect(graph.incomingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(graph.outgoingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @Test func computedPropertiesAndReversalKeepTheSortedLookupDirection() throws {
        let input = SinglePass()
        let sorted = input.undirected().orderingOutgoingEdges { index($0) > index($1) }
        let cached = try sorted.reversed().withTaskCancellation { graph in
            graph.withEdgeProperty(for: Fee.self) { _, _ in
                Issue.record("Lookup does not require the computed property")
                return 0
            }.memoized().memoized()
        }
        #expect(cached.edge(from: 1, to: 0).map(index) == 5)
        #expect(cached.incomingEdges(of: 0).map(index) == [7, 6, 5, 2, 0])
        #expect(cached.outgoingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(input.reads == 2)
    }

    @MainActor
    @Test func cancelledLookupRetriesTheFirstComparison() async throws {
        let input = SinglePass()
        var comparisons = 0
        let cached = try input.undirected().withTaskCancellation { graph in
            graph.orderingOutgoingEdges { left, right in
                comparisons += 1
                if comparisons == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return index(left) > index(right)
            }.memoized()
        }
        await Task { @MainActor in
            #expect(cached.edge(from: 0, to: 1) == nil)
        }.value
        #expect(comparisons == 1)
        #expect(cached.edge(from: 0, to: 1).map(index) == 5)
        #expect(comparisons > 1)
        #expect(cached.incomingEdges(of: 0).map(index) == [1, 3, 7, 4, 6])
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @Test(arguments: FirstRead.allCases, [false, true])
    func memoizedFilterLookupSharesItsInput(first: FirstRead, reverse: Bool) {
        let input = SinglePass()
        var checked: [Int] = []
        let filtered = input.undirected().filterEdges { edge in
            checked.append(index(edge))
            return edge.base != 1
        }
        func exercise<G: EdgeLookupGraph & BidirectionalGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Step {
            if first == .incoming { _ = graph.inDegree(of: 0) }
            if first == .outgoing { _ = graph.outDegree(of: 0) }
            let copy = graph
            #expect(copy.edge(from: reverse ? 1 : 0, to: reverse ? 0 : 1).map(index) == 0)
            if first == .lookup {
                #expect(checked == [0])
                #expect(input.reads == 1)
            }
            #expect(graph.edge(from: 0, to: 0).map(index) == 6)
            let outgoing = [0, 6, 5, 7]
            let incoming = [1, 7, 4, 6]
            #expect(graph.outgoingEdges(of: 0).map(index) == (reverse ? incoming : outgoing))
            #expect(graph.incomingEdges(of: 0).map(index) == (reverse ? outgoing : incoming))
            #expect(copy.edge(from: 0, to: 0).map(index) == 6)
            #expect(input.reads == 2)
        }
        if reverse { exercise(filtered.reversed().memoized(capacity: 1)) } else { exercise(filtered.memoized(capacity: 1)) }
    }
}

extension FilteredInputTests {
    @MainActor
    @Test func cancelledFilterLookupKeepsOnlyTheInput() async throws {
        let input = SinglePass()
        var checked: [Int] = []
        let cached = try input.undirected().withTaskCancellation { graph in
            graph.filterEdges { edge in
                checked.append(index(edge))
                if checked.count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return edge.base != 1
            }.memoized()
        }
        await Task { @MainActor in
            #expect(cached.edge(from: 0, to: 0) == nil)
        }.value
        #expect(checked == [0, 2])
        #expect(input.reads == 1)
        #expect(cached.edge(from: 0, to: 0).map(index) == 6)
        #expect(checked == [0, 2, 0, 2, 6])
        #expect(cached.outgoingEdges(of: 0).map(index) == [0, 6, 5, 7])
        #expect(cached.incomingEdges(of: 0).map(index) == [1, 7, 4, 6])
        #expect(input.reads == 2)
    }

    @Test(arguments: FirstRead.allCases)
    func outerLookupRetainsItsInputAcrossInnerEviction(first: FirstRead) {
        let input = SinglePass()
        let inner = input.undirected().filterEdges { $0.base != 1 }.memoized(capacity: 1)
        let outer = inner.memoized()
        switch first {
            case .incoming: #expect(outer.inDegree(of: 0) == 4)
            case .outgoing: #expect(outer.outDegree(of: 0) == 4)
            case .lookup:
                #expect(outer.edge(from: 0, to: 1).map(index) == 0)
                #expect(input.reads == 1)
        }
        _ = inner.outDegree(of: 1)
        #expect(outer.edge(from: 0, to: 1).map(index) == 0)
        #expect(outer.outgoingEdges(of: 0).map(index) == [0, 6, 5, 7])
        #expect(outer.incomingEdges(of: 0).map(index) == [1, 7, 4, 6])
        #expect(input.reads == 4)
    }
}

extension FilteredInputTests {
    @Test(arguments: [false, true])
    func repeatedLookupsReuseMatchesWithoutFinishingTheRow(reverse: Bool) {
        let input = SinglePass()
        var checked: [Int] = []
        let filtered = input.undirected().filterEdges { edge in
            checked.append(index(edge))
            return edge.base != 1
        }
        func exercise<G: EdgeLookupGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Step {
            for _ in 0 ..< 4 {
                #expect(graph.edge(from: 0, to: 0).map(index) == 6)
                #expect(graph.edge(from: reverse ? 1 : 0, to: reverse ? 0 : 1).map(index) == 0)
            }
        }
        if reverse { exercise(filtered.reversed().memoized()) } else { exercise(filtered.memoized()) }
        #expect(checked == [0, 2, 6, 0])
        #expect(input.reads == 1)
    }
}

import Testing

@testable import Graphs

struct RowReplayOperationCountTests {
    @Test(arguments: [1, 4, 12, 24])
    func aPredecessorSelectionChecksEachRelevantEdgeOnce(layers: Int) throws {
        // There are 2^layers optimal routes to the midpoint and as many more
        // continuations. Only the first half belongs to its predecessor subgraph.
        let graph = GraphFamily.diamonds.make(size: 2 * layers).graph
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let sources = graph.sources.count
        let destinations = graph.destinations.count
        let rows = graph.rows
        let pulls = graph.edgePulls
        let selection = try #require(saved.predecessorSubgraph(to: 3 * layers, in: graph))
        let relevant = Array(0 ..< 4 * layers)
        #expect(graph.sources.dropFirst(sources).sorted() == relevant)
        #expect(graph.destinations.dropFirst(destinations).sorted() == relevant)
        #expect(graph.rows == rows && graph.edgePulls == pulls)
        #expect(Set(selection.vertices()) == Set(0 ... 3 * layers))
    }

    @Test(arguments: [4, 16, 64])
    func aSavedSelectionListsOnlyTheRequestedPrefix(size: Int) throws {
        let input = GraphFamily.chain.make(size: size).graph
        let graph = input.induced(by: 0 ... size)
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        #expect(saved.selectedIncidences == nil)
        let paths = try #require(saved.predecessorSubgraph(to: size, in: graph))
        let rows = input.rows
        let sources = input.sources.count
        let destinations = input.destinations.count
        var first = paths.edges().makeIterator()
        var second = paths.edges().makeIterator()
        #expect(first.next() == 0)
        #expect(first.next() == 1)
        #expect(second.next() == 0)
        #expect(input.rows == rows)
        #expect(input.sources.dropFirst(sources).allSatisfy { $0 == 0 || $0 == 1 })
        #expect(input.destinations.dropFirst(destinations).allSatisfy { $0 == 0 || $0 == 1 })
    }

    @Test(arguments: [4, 16, 64])
    func pairedListingsReuseSavedRowsUnlessOrderChanges(size: Int) throws {
        let input = GraphFamily.chain.make(size: size).graph
        let links = input.undirected()
        func check<G: VertexListGraph & BidirectionalGraph>(_ graph: G) throws
        where G.VertexDescriptor == Int, G.EdgeDescriptor == UndirectedGraphView<CountedGraph>.EdgeDescriptor {
            let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            #expect(saved.selectedIncidences == nil)
            let paths = try #require(saved.predecessorSubgraph(to: size, in: graph))
            #expect(!paths.isUndirected)
            #expect(paths.reversed().reachableVertices(from: size) == Set(0 ... size))
        }
        try check(links.filterEdges { !$0.flipped })
        try check(links.induced(by: 0 ... size))
        #expect(input.rows.count == 2 * (size + 1))
        #expect(input.incomingRows.count == 2 * (size + 1))
    }

    @Test(arguments: [4, 16, 64])
    func uniquePredecessorsDoNotRetainOtherIncomingCandidates(size: Int) throws {
        // Every vertex has a direct route and many longer alternatives.
        let input = GraphFamily.dense.make(size: size).graph
        let graph = input.undirected().filterEdges { !$0.flipped }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let incoming = try #require(saved.incoming)
        let retained = incoming.values.reduce(0) { $0 + $1.count }
        #expect(retained == size - 1)
        let paths = try #require(saved.predecessorSubgraph(to: size - 1, in: graph))
        #expect(paths.incomingEdges(of: size - 1).map(\.base) == [size - 1])
        #expect(input.rows.count == size)
        #expect(input.incomingRows.count == size)
    }

    private final class Counter { var hashes = 0 }
    private struct Key: Hashable {
        let id: Int
        let counter: Counter
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) {
            counter.hashes += 1
            hasher.combine(id)
        }
    }

    @Test(arguments: [1, 8, 128], [false, true])
    func installingEndpointsReusesTheRowLookup(size: Int, reverse: Bool) {
        let counter = Counter()
        let keys = (0 ..< size).map { Key(id: $0, counter: counter) }
        let graph = InlineGraph(edges: keys.map { ($0, $0) }).indexingIncomingEdges()
        let ordered = graph.orderingOutgoingEdges { $0.destination.id < $1.destination.id }

        func check<G: BidirectionalGraph & EdgeLookupGraph>(_ view: G) where G.VertexDescriptor == Key {
            let cache = view.memoized()
            for key in keys {
                let row = reverse ? cache.inDegree(of: key) : cache.outDegree(of: key)
                #expect(row == 1)
            }
            // Each first lookup installs the endpoint prefix in the slot it just found.
            counter.hashes = 0
            let found = keys.allSatisfy { cache.edge(from: $0, to: $0) != nil }
            let hashes = counter.hashes
            #expect(found)
            #expect(hashes <= size)
        }
        if reverse { check(ordered.reversed()) } else { check(ordered) }
    }

    @Test(arguments: [8, 64, 512])
    func savingFullyReachedLabelsHashesEachListedVertexOnce(size: Int) {
        let counter = Counter()
        let keys = (0 ..< size).map { Key(id: $0, counter: counter) }
        let graph = InlineGraph(vertices: keys) { _ -> [Key] in [] }
        var labels = OptimalPredecessors<InlineGraph<Key, SimpleEdge<Key>>, Int>(source: keys[0])
        for key in keys { labels.costs[key] = key.id }
        // Isolate finalizing the row from the work of the search. Allow one
        // membership check per vertex and one removal for the source.
        let saved = graph.savedPaths(from: keys[0], sharing: nil) { _ in
            counter.hashes = 0
            return labels
        }
        let hashes = counter.hashes
        #expect(hashes <= size + 1)
        #expect(keys.allSatisfy { saved.distance(to: $0) == .finite($0.id) })
    }

    @Test func aForeignStartCannotStandInForAnUnreachableVertex() {
        let graph = InlineGraph(vertices: [1]) { _ -> [Int] in [] }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        #expect(saved.distances == [0: .finite(0), 1: .infinite])
    }

    @Test func snapshotSearchesCanReopenRowsWithoutAReplayBuffer() {
        typealias Snapshot = IncidenceSnapshot<Int, Int>
        #expect(!SearchRows<Snapshot>.needsReplay)
        #expect(!SearchRows<FilteredGraphView<Snapshot>>.needsReplay)
        #expect(!SearchRows<CancellableGraphView<Snapshot>>.needsReplay)
        #expect(!SearchRows<CancellableGraphView<FilteredGraphView<Snapshot>>>.needsReplay)
        #expect(SearchRows<CancellableGraphView<CountedGraph>>.needsReplay)
        #expect(SearchRows<CountedGraph>.needsReplay)
        #expect(SearchRows<FilteredGraphView<CountedGraph>>.needsReplay)
    }

    @Test(arguments: [1, 8, 128])
    func snapshotRowsShareTheirExistingStorage(size: Int) throws {
        let graph = GraphFamily.parallel.make(size: size).graph.snapshot()
        let rows = SearchRows<IncidenceSnapshot<Int, Int>>([])
        let original = graph.outgoingEdges(of: 0)
        let retained = rows.prefix(graph, 0)
        #expect(retained.element(at: 0) == 0)
        #expect(rows.prefix(graph, 0) === retained)
        try #require(retained.values.count == size)
        let shared = original.withUnsafeBufferPointer { source in
            retained.values.withUnsafeBufferPointer { $0.baseAddress == source.baseAddress }
        }
        #expect(shared)
        #expect(retained.element(at: size - 1) == size - 1)
        #expect(retained.element(at: size) == nil)
    }

    @Test func filteredSnapshotEvaluatesOnlyNewEdgesDuringReplay() {
        let snapshot = GraphFamily.parallel.make(size: 8).graph.snapshot()
        var examined: [Int] = []
        let graph = snapshot.filterEdges { edge in
            examined.append(edge)
            return !edge.isMultiple(of: 2)
        }
        let rows = SearchRows<FilteredGraphView<IncidenceSnapshot<Int, Int>>>([])
        let first = rows.prefix(graph, 0)
        #expect(examined.isEmpty)
        #expect(first.element(at: 0) == 1)
        #expect(examined == [0, 1])

        let second = rows.prefix(graph, 0)
        #expect(second.element(at: 0) == 1)
        #expect(examined == [0, 1])
        #expect(second.element(at: 1) == 3)
        #expect(first.element(at: 1) == 3)
        #expect(examined == [0, 1, 2, 3])
    }

    @Test func aStreamReadsOnlyTheRequestedPrefix() {
        let graph = GraphFamily.parallel.make(size: 8).graph
        let rows = SearchRows<CountedGraph>([])
        let first = rows.prefix(graph, 0)
        #expect(graph.sequences.first?.pulls == 0)
        #expect(first.element(at: 0) == 0)
        let second = rows.prefix(graph, 0)
        #expect(second.element(at: 0) == 0)
        #expect(graph.sequences.first?.pulls == 1)
        #expect(second.element(at: 1) == 1)
        #expect(first.element(at: 1) == 1)
        #expect(graph.sequences.first?.pulls == 2)
        #expect(graph.rows == [0])
    }
}

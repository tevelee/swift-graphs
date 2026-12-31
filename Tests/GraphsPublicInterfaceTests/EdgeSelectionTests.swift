import Graphs
import Testing

struct EdgeSelectionTests {
    @Test func cuttingAnUndirectedTreeKeepsBothDirectionsAndAllIsolates() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 2)
            (1, 2, 3)
        }.undirected()
        let tree = try #require(graph.tree())
        let reverse = try #require(tree.edge(from: 2, to: 1))
        let forest = tree.retainingEdges([reverse, reverse])
        #expect(forest.treeCount == 2 && forest.edgeCount == 1)
        #expect(forest.distanceSums() == [0: 0, 1: 1, 2: 1])
        #expect(forest.path(from: 1, to: 2)?.edges.map { forest[$0] } == [3])
        #expect(forest.path(from: 2, to: 1)?.edges == [reverse])
        #expect(tree.induced(byEdges: [reverse]).treeCount == 1)
        #expect(forest.retainingEdges([]).treeCount == 3)
    }

    @Test func removingAParentCreatesANewRoot() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let tree = try #require(graph.rooted(at: 0))
        let retained = try #require(tree.parentEdge(of: 2))
        let forest = tree.retainingEdges([retained])
        #expect(Array(forest.roots()) == [0, 1])
        #expect(forest.heights() == [0: 0, 1: 1, 2: 0])
        #expect(forest.parent(of: 1) == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func aSpanningTreeCanBeCutWithoutReindexing() throws {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 2)
                (1, 2, 3)
                (0, 2, 9)
            }.undirected()
            let network = try #require(graph.minimumSpanningTree(weight: .value))
            let remaining = network.retainingEdges(network.edges().filter { network[$0] < 3 })
            #expect(remaining.treeCount == 2)
            #expect(remaining.distanceSums() == [0: 1, 1: 1, 2: 0])
        }
    #endif

    @Test func directedSelectionsDistinguishParallelEdgesAndRetainOriginalDescriptors() throws {
        let graph = WeightedGraph<Int, Int>(vertices: [3]) {
            (0, 1, 1)
            (0, 1, 2)
            (1, 0, 3)
            (1, 2, 4)
            (0, 2, 5)
        }
        let second = try #require(graph.edges().first { graph[$0] == 2 })
        let last = try #require(graph.edges().first { graph[$0] == 4 })
        var input = [last, second, second].makeIterator()
        let route = graph.induced(byEdges: AnySequence { AnyIterator { input.next() } })
        #expect(route.vertices() == [1, 2, 0])
        #expect(route.edges().map { route[$0] } == [4, 2])
        #expect(route.edge(from: 0, to: 1) == second)
        #expect(route.edge(from: 1, to: 0) == nil)
        #expect(route.edge(from: 0, to: 2) == nil)
        let spanning = graph.retainingEdges([last, second])
        #expect(spanning.vertexCount == 4)
        #expect(spanning.edgeCount == 2)
        #expect(spanning.induced(by: route.vertices()).edgeCount == 2)
        #expect(spanning.induced(byEdges: [second]).vertices() == [0, 1])
        let hidden = spanning.filterEdges { $0 == last }.induced(byEdges: [second])
        #expect(hidden.vertexCount == 0)
        #expect(graph.induced(byEdges: []).vertexCount == 0)
        #expect(graph.retainingEdges([]).vertexCount == 4)
    }

    @Test func symmetricSelectionPairsBothEndsOfAnEdgeAndBothIncidencesOfALoop() throws {
        let base = WeightedGraph<Int, Int>(vertices: [2]) {
            (0, 1, 7)
            (0, 1, 8)
            (1, 1, 9)
            (1, 0, 10)
        }
        let graph = base.undirected()
        let backwards = try #require(graph.outgoingEdges(of: 1).first { graph[$0] == 8 })
        let loop = try #require(graph.outgoingEdges(of: 1).first { $0.flipped && graph[$0] == 9 })
        let selected = graph.induced(byEdges: [backwards, backwards, loop])
        #expect(selected.vertices() == [1, 0])
        #expect(selected.exposesBothIncidences)
        #expect(selected.degree(of: 1) == 3)
        #expect(selected.degree(of: 0) == 1)
        #expect(selected.outgoingEdges(of: 0).map { selected[$0] } == [8])
        let edges = selected.edges()
        #expect(edges.map { selected[$0] }.sorted() == [8, 9])
        #expect(edges.map { selected[$0] }.sorted() == [8, 9])
        let again = selected.reversed().retainingEdges([backwards]).induced(by: [0, 1])
        #expect(again.exposesBothIncidences)
        #expect(again.edgeCount == 1)
        #expect(again.outDegree(of: 0) == 1)
        #expect(again.outDegree(of: 1) == 1)
        #expect(graph.induced(byEdges: []).vertexCount == 0)
        #expect(graph.retainingEdges([]).vertexCount == 3)
    }

    @Test func anAsymmetricBaseKeepsOrientationUntilTheLastSplitPairIsRemoved() throws {
        let base = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 2, 2)
        }
        let graph = base.undirected()
        let mixed = graph.filterEdges { !($0.flipped && graph[$0] == 2) }
        #expect(!mixed.exposesBothIncidences)
        let backward = try #require(mixed.outgoingEdges(of: 1).first { $0.flipped })
        let only = mixed.induced(byEdges: [backward])
        #expect(!only.exposesBothIncidences)
        #expect(only.outDegree(of: 0) == 0)
        #expect(only.outDegree(of: 1) == 1)
        let symmetric = mixed.induced(by: [0, 1])
        #expect(symmetric.exposesBothIncidences)
        #expect(symmetric.edgeCount == 1)
        #expect(symmetric.retainingEdges([backward]).exposesBothIncidences)
        #expect(symmetric.induced(byEdges: [backward]).degree(of: 0) == 1)
    }

    private struct Road: UndirectedIncidenceGraph {
        typealias VertexDescriptor = Bool
        struct EdgeDescriptor { let from: Bool }
        func outgoingEdges(of vertex: Bool) -> [EdgeDescriptor] { [EdgeDescriptor(from: vertex)] }
        func outDegree(of vertex: Bool) -> Int { 1 }
        func source(of edge: EdgeDescriptor) -> Bool? { edge.from }
        func destination(of edge: EdgeDescriptor) -> Bool? { !edge.from }
        func edgeIdentity(of edge: EdgeDescriptor) -> Int { 0 }
    }

    @Test func undirectedIdentityDoesNotRequireHashableIncidences() {
        let road = Road()
        let reverse = Road.EdgeDescriptor(from: true)
        let retained = road.retainingEdges([reverse])
        #expect(retained.outDegree(of: false) == 1)
        let sub = road.induced(byEdges: [reverse])
        #expect(sub.vertices() == [true, false])
        #expect(sub.exposesBothIncidences)
        #expect(sub.edgeCount == 1)
        #expect(sub.outDegree(of: false) == 1)
    }

    @Test func vertexFiltersKeepBothIncidencesWithoutEnumeration() {
        let road = Road().filterVertices { _ in true }.filterVertices { _ in true }
        let reverse = Road.EdgeDescriptor(from: true)
        let retained = road.retainingEdges([reverse])
        #expect(road.exposesBothIncidences)
        #expect(retained.outDegree(of: false) == 1)
        #expect(retained.outDegree(of: true) == 1)
        let induced = road.induced(byEdges: [reverse])
        #expect(induced.exposesBothIncidences)
        #expect(induced.edgeCount == 1)
        #expect(induced.outDegree(of: false) == 1)

        let oneWay = road.filterEdges { $0.from }.filterVertices { _ in true }
        #expect(!oneWay.exposesBothIncidences)
        #expect(oneWay.retainingEdges([reverse]).outDegree(of: false) == 0)
    }

    @Test func nilEdgePredicateKeepsBothEndsOfAnUnlistedRoad() {
        let road = Road()
        let reverse = Road.EdgeDescriptor(from: true)
        for view in [
            road.filterVertices { _ in true },
            road.filtered(includeVertex: { _ in true }, includeEdge: nil),
            road.filterVertices { _ in true }.filtered(includeVertex: { _ in true }, includeEdge: nil),
        ] {
            #expect(view.exposesBothIncidences)
            #expect(view.retainingEdges([reverse]).outDegree(of: false) == 1)
            #expect(view.induced(byEdges: [reverse]).outDegree(of: false) == 1)
        }

        let oneWay = road.filterEdges { $0.from }.filtered(includeVertex: { _ in true }, includeEdge: nil)
        #expect(!oneWay.exposesBothIncidences)
        #expect(oneWay.retainingEdges([reverse]).outDegree(of: false) == 0)
    }

    @Test func vertexFiltersDoNotScanAnUndirectedGraphToProveSymmetry() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 2)
            (1, 2, 3)
            (1, 1, 4)
        }.undirected()
        var reads: [Int] = []
        let view = graph.filterVertices { vertex in
            reads.append(vertex)
            return vertex != 2
        }
        #expect(view.exposesBothIncidences)
        #expect(graph.filtered(includeVertex: view.includeVertex, includeEdge: nil).exposesBothIncidences)
        #expect(view.filtered(includeVertex: view.includeVertex, includeEdge: nil).exposesBothIncidences)
        #expect(view.memoized().reversed().filterVertices { _ in true }.exposesBothIncidences)
        #expect(reads.isEmpty)
        #expect(view.edgeCount == 2)
        #expect(view.degree(of: 1) == 3)
    }

    @Test func selectionHonorsCancellationOfTheSuppliedSequence() async {
        let reads = await Task {
            let graph = WeightedGraph<Int, Int> { (0, 1, 2) }
            var count = 0
            let input = (0 ..< 1_000).lazy.map { _ in
                count += 1
                if count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return graph.edges().first!
            }
            _ = try? graph.withTaskCancellation { $0.retainingEdges(input).edgeCount }
            return count
        }.value
        #expect(reads == 2)
    }
}

extension EdgeSelectionTests {
    @MainActor
    @Test(arguments: [false, true])
    func interruptedSelectionKeepsNoVerticesOrEndpoints(byEdge: Bool) async throws {
        typealias Network = CancellableGraphView<InlineGraph<Int, SimpleEdge<Int>>>
        let graph = try InlineGraph(edges: [(0, 1), (1, 2)]).withTaskCancellation { $0 }
        var vertices: InducedSubgraph<Network>?
        var edges: InducedSubgraph<SelectedEdges<Network>>?
        var reads: [Int] = []
        await Task { @MainActor in
            let input = (0 ... 2).lazy.map { vertex in
                reads.append(vertex)
                if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }
            if byEdge {
                edges = graph.induced(byEdges: input.map { SimpleEdge(source: $0, destination: $0 + 1) })
            } else {
                vertices = graph.induced(by: input)
            }
        }.value
        #expect(reads == [0, 1])
        if byEdge {
            let selection = try #require(edges)
            #expect(selection.vertices().isEmpty)
            #expect(selection.base.outDegree(of: 0) == 0)
        } else {
            let selection = try #require(vertices)
            #expect(selection.vertices().isEmpty)
            #expect(!selection.contains(vertex: 0))
        }
    }

    @MainActor
    @Test func interruptedIdentitySelectionCannotExposeOneRoadLater() async throws {
        let graph = try Road().withTaskCancellation { $0 }
        var saved: SelectedEdges<CancellableGraphView<Road>>?
        await Task { @MainActor in
            let edges = [true, false].lazy.map { from in
                if !from { withUnsafeCurrentTask { $0?.cancel() } }
                return Road.EdgeDescriptor(from: from)
            }
            saved = graph.retainingEdges(edges)
        }.value
        let selection = try #require(saved)
        #expect(selection.outDegree(of: true) == 0)
        #expect(selection.outDegree(of: false) == 0)
    }
}

extension EdgeSelectionTests {
    private final class Link: EdgeProtocol, Hashable {
        let source = 0
        let destination = 1
        var onHash: (() -> Void)?

        static func == (lhs: Link, rhs: Link) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            onHash?()
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @MainActor
    @Test func cancellationWhileIndexingAnEdgeDiscardsItsEndpointsToo() async throws {
        let link = Link()
        let input = LazyIncidenceGraph(edges: { (v: Int) in v == 0 ? [link] : [] })
        let graph = try input.withTaskCancellation { $0 }
        typealias Network = CancellableGraphView<LazyIncidenceGraph<Int, Link, [Link]>>
        var saved: InducedSubgraph<SelectedEdges<Network>>?
        link.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
        await Task { @MainActor in
            saved = graph.induced(byEdges: [link])
            #expect(Task.isCancelled)
        }.value
        link.onHash = nil
        let selection = try #require(saved)
        #expect(selection.vertices().isEmpty)
        #expect(selection.base.outDegree(of: 0) == 0)
    }
}

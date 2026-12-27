import Graphs
import Testing

struct EdgeLookupTests {
    private struct Rows: IncidenceGraph, EdgeLookupGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0, 1, 2] : [] }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
        func source(of edge: Int) -> Int? { (0 ... 2).contains(edge) ? 0 : nil }
        func destination(of edge: Int) -> Int? { (0 ... 2).contains(edge) ? min(2, edge + 1) : nil }
    }

    @Test func allParallelEdgesOnlyNeedOutgoingIncidences() {
        struct Stop: Equatable { let id: Int }
        final class Services: IncidenceGraph {
            typealias VertexDescriptor = Stop
            typealias EdgeDescriptor = Int
            var opened: [Int] = []
            var checked: [Int] = []
            func outgoingEdges(of vertex: Stop) -> [Int] {
                opened.append(vertex.id)
                return vertex.id == 0 ? [4, 3, 1, 2] : []
            }
            func source(of edge: Int) -> Stop? { Stop(id: 0) }
            func destination(of edge: Int) -> Stop? {
                checked.append(edge)
                return Stop(id: edge % 2 + 1)
            }
        }
        func services<G: IncidenceGraph>(_ graph: G) -> [G.EdgeDescriptor] where G.VertexDescriptor == Stop {
            graph.edges(from: Stop(id: 0), to: Stop(id: 1))
        }
        let graph = Services()
        #expect(services(graph) == [4, 2])
        #expect(graph.opened == [0])
        #expect(graph.checked == [4, 3, 1, 2])
    }

    @Test func hiddenEndpointsLeaveSinglePassRowsAvailableThroughViews() throws {
        struct Stop: Equatable { let id: Int }
        enum Label: VertexProperty { static let defaultValue = "" }
        final class Services: BidirectionalGraph {
            typealias VertexDescriptor = Stop
            typealias EdgeDescriptor = Int
            var departures = [0: [4, 3, 2], 2: [5]]
            var arrivals = [1: [2, 5, 4], 2: [3]]
            func outgoingEdges(of vertex: Stop) -> [Int] { departures.removeValue(forKey: vertex.id) ?? [] }
            func incomingEdges(of vertex: Stop) -> [Int] { arrivals.removeValue(forKey: vertex.id) ?? [] }
            func source(of edge: Int) -> Stop? { Stop(id: edge == 5 ? 2 : 0) }
            func destination(of edge: Int) -> Stop? { Stop(id: edge == 3 ? 2 : 1) }
        }

        let start = Stop(id: 0)
        let end = Stop(id: 1)
        let hidden = Stop(id: 2)
        let routes = Services().filterVertices { $0 != hidden }
        let labeled = routes.withVertexProperty(for: Label.self) { _, _ in "" }
        #expect(labeled.edges(from: start, to: hidden).isEmpty)
        #expect(routes.edges(from: start, to: end) == [4, 2])
        let reversed = routes.reversed()
        #expect(reversed.edges(from: end, to: hidden).isEmpty)
        #expect(reversed.edges(from: end, to: start) == [2, 4])

        let checked = Services().filterVertices { $0 != hidden }
        try checked.withTaskCancellation { graph in
            #expect(graph.edges(from: start, to: hidden).isEmpty)
            #expect(graph.edges(from: start, to: end) == [4, 2])
        }
    }

    @Test func clientGraphsCanUseTheDefaultRowScan() {
        func first<G: EdgeLookupGraph>(_ graph: G) -> G.EdgeDescriptor? where G.VertexDescriptor == Int {
            graph.edge(from: 0, to: 2)
        }
        let rows = Rows()
        #expect(first(rows) == 1)
        #expect(rows.edge(from: 2, to: 0) == nil)
        #expect(rows.edge(from: 0, to: 0) == nil)
    }

    @Test func undirectedViewsFindAnEdgeFromEitherEnd() throws {
        let roads = WeightedGraph<String, Int>(edges: [("a", "b", 1), ("a", "b", 2), ("c", "a", 3)]).undirected()
        let there = try #require(roads.edge(from: "a", to: "b"))
        let back = try #require(roads.edge(from: "b", to: "a"))
        #expect(roads.source(of: back) == "b" && roads.destination(of: back) == "a")
        #expect(roads.edgeIdentity(of: there) == roads.edgeIdentity(of: back))
        #expect(roads.edges(from: "a", to: "b").count == 2)
        #expect(roads.edge(from: "b", to: "c") == nil)
    }

    @Test func generatedGraphsLookUpAnEdgeInOneRow() {
        var requests: [Int] = []
        let doubling = LazyIncidenceGraph { (v: Int) in
            requests.append(v)
            return [2 * v, 2 * v + 1]
        }
        #expect(doubling.edge(from: 5, to: 11) == SimpleEdge(source: 5, destination: 11))
        #expect(doubling.edge(from: 5, to: 12) == nil)
        #expect(requests == [5, 5])
        #expect(LazyTree(root: 1) { (v: Int) in [2 * v, 2 * v + 1] }.edge(from: 1, to: 3) != nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
        @Test func bipartiteStorageLooksUpAnEdge() {
            var shifts = BipartiteAdjacencyList()
            let ann = shifts.addVertex(to: .left)
            let monday = shifts.addVertex(to: .right)
            shifts.addVertex(to: .right)
            let shift = shifts.addEdge(from: ann, to: monday)
            #expect(shifts.edge(from: ann, to: monday) == shift)
            #expect(shifts.edge(from: monday, to: ann) == nil)
        }
    #endif

    @Test func storageGuideConfigurationsAreAvailableToClients() {
        func check<S: EdgeStorage>(_ store: S) where S.Vertex == OrderedVertexStorage.Vertex {
            var graph = StorageBackedAdjacencyList(edgeStorage: store)
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(Array(graph.successors(of: a)) == [b])
            #expect(Array(graph.predecessors(of: b)) == [a])
        }
        check(OrderedEdgeStorage())
        check(OrderedEdgeStorage().indexed())
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            check(CSREdgeStorage())
            check(COOEdgeStorage())
            check(BinaryEdgeStore())
        #endif
    }
}

extension EdgeLookupTests {
    private final class Index: EdgeLookupGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var reads = 0

        func edge(from source: Int, to destination: Int) -> Int? {
            reads += 1
            withUnsafeCurrentTask { $0?.cancel() }
            return 7
        }
    }

    private func lookup<G: EdgeLookupGraph>(_ graph: G) -> Int? where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
        graph.edge(from: 0, to: 2)
    }

    @Test(arguments: [false, true])
    func cancellingAnIndexedLookupDiscardsItsAnswer(alreadyCancelled: Bool) async {
        await Task {
            let index = Index()
            var answers: [Int?] = []
            let finished: Void? = try? index.withTaskCancellation { graph in
                if alreadyCancelled { withUnsafeCurrentTask { $0?.cancel() } }
                answers.append(lookup(graph))
                answers.append(lookup(graph))
            }
            #expect(finished == nil)
            #expect(answers == [nil, nil])
            #expect(index.reads == (alreadyCancelled ? 0 : 1))
            #expect(lookup(index) == 7)
        }.value
    }

    @Test(arguments: [0, 1, 2, 3, 4])
    func cancellingAnAllMatchesLookupDiscardsThePrefix(stop: Int) async {
        await Task {
            let rows = FilteredLookupTests.Rows()
            rows.cancelAt = stop
            let finished: Void? = try? rows.withTaskCancellation { graph in
                let ordered = graph.orderingOutgoingEdges(by: <)
                #expect(ordered.edges(from: 0, to: 2).isEmpty)
                #expect(ordered.edges(from: 0, to: 2).isEmpty)
            }
            #expect(finished == nil)
            #expect(rows.destinations == Array(0 ... stop))
            #expect(rows.opened == [0])
            #expect(rows.orderingOutgoingEdges(by: <).edges(from: 0, to: 2) == [2, 3, 4])
        }.value
    }

    @Test(arguments: [0, 1, 2])
    func cancellingADestinationStopsTheBufferedScan(stop: Int) async {
        await Task {
            let rows = FilteredLookupTests.Rows()
            rows.cancelAt = stop
            let finished: Void? = try? rows.withTaskCancellation { graph in
                let ordered = graph.orderingOutgoingEdges(by: <)
                #expect(lookup(ordered) == nil)
                #expect(lookup(ordered) == nil)
            }
            #expect(finished == nil)
            #expect(rows.destinations == Array(0 ... stop))
            #expect(rows.opened == [0])
            #expect(lookup(rows.orderingOutgoingEdges(by: <)) == 2)
        }.value
    }
}

extension EdgeLookupTests {
    private final class Fork: BinaryIncidenceGraph, RootedForest {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var checked: [Int] = []

        func leftEdge(of vertex: Int) -> Int? { vertex == 0 ? 2 : nil }
        func rightEdge(of vertex: Int) -> Int? { vertex == 0 ? 1 : nil }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [2, 1] : [] }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 2 : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            checked.append(edge)
            withUnsafeCurrentTask { $0?.cancel() }
            return edge
        }
    }

    @Test func mirroredLookupStopsBeforeTheSecondChild() async {
        await Task {
            let tree = Fork()
            let finished: Void? = try? tree.withTaskCancellation { graph in
                #expect(lookup(graph.mirrored()) == nil)
            }
            #expect(finished == nil)
            #expect(tree.checked == [1])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        private struct State: Equatable {
            static func == (_: Self, _: Self) -> Bool {
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
        }

        @Test func expandedLookupDiscardsAnInterruptedEqualityCheck() async {
            await Task {
                let finished: Void? = try? Rows().withTaskCancellation { graph in
                    let view = graph.expanded(initialState: State()) { state, _ in state }
                    #expect(view.edge(from: view.start(at: 0), to: view.start(at: 2)) == nil)
                }
                #expect(finished == nil)
            }.value
        }
    #endif

    @Test(arguments: [false, true])
    func selectedLookupChecksEachCandidateOnce(induced: Bool) throws {
        let input = FilteredLookupTests.Rows()
        try input.withTaskCancellation { graph in
            let match = induced ? lookup(graph.induced(by: [0, 1, 2])) : lookup(graph.retainingEdges([0, 1, 2, 3]))
            #expect(match == 2)
            #expect(input.destinations == [0, 1, 2])
        }
    }
}

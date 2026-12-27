import Graphs
import Testing

struct ViewAdjacencyTests {
    private func neighbors<G: AdjacencyGraph>(_ graph: G, of vertex: G.VertexDescriptor) -> [G.VertexDescriptor] {
        Array(graph.adjacentVertices(of: vertex))
    }

    @Test func selectionsPreserveOrderAndParallelEdges() throws {
        let roads = WeightedGraph<Int, Int> {
            (0, 1, 7)
            (0, 2, 4)
            (0, 1, 3)
            (0, 0, 5)
            (2, 0, 1)
        }
        let selected = roads.filterEdges { roads[$0] < 6 }
        #expect(neighbors(selected, of: 0) == [2, 1, 0])
        let local = roads.induced(by: [0, 1])
        #expect(neighbors(local, of: 0) == [1, 1, 0])
        #expect(neighbors(local, of: 2).isEmpty)
        let first = try #require(roads.edge(from: 0, to: 1))
        let loop = try #require(roads.edge(from: 0, to: 0))
        #expect(neighbors(roads.retainingEdges([loop, first]), of: 0) == [1, 0])
        let ordered = selected.orderingOutgoingEdges { roads[$0] < roads[$1] }
        #expect(neighbors(ordered, of: 0) == [1, 2, 0])
        #expect(neighbors(ordered.reversed(), of: 0) == [0, 2])
    }

    @Test func undirectedAdjacencyIncludesBothEndsOfALoop() {
        let graph = InlineGraph(edges: [(0, 1), (2, 0), (0, 0)]).indexingIncomingEdges()
        // The index scans vertex 0 before vertex 2, so the loop arrives first.
        #expect(neighbors(graph.reversed(), of: 0) == [0, 2])
        #expect(neighbors(graph.undirected(), of: 0) == [1, 0, 0, 2])
        #expect(neighbors(graph.reversed().filterVertices { $0 != 2 }, of: 0) == [0])
    }

    @Test func mirroredAdjacencyFollowsChildOrder() {
        let tree = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }.memoized()
        #expect(neighbors(tree.mirrored(), of: 0) == [2, 1])
    }

    @Test func treeAdjacencyFollowsTheResultOrientationAndSelection() throws {
        let roads = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4]) {
            (1, 0, 1)
            (1, 2, 1)
            (2, 3, 1)
        }
        let forest = try #require(roads.undirected().forest())
        let tree = try #require(forest.tree(containing: 0))
        #expect(neighbors(forest, of: 0) == [1])
        #expect(neighbors(forest, of: 4).isEmpty)
        #expect(neighbors(tree, of: 1) == [0, 2])
        let rooted = try #require(tree.rooted(at: 3))
        #expect(neighbors(rooted, of: 1) == [0])
        let branch = try #require(rooted.subtree(rootedAt: 1))
        #expect(neighbors(branch, of: 2).isEmpty)

        let link = try #require(roads.edge(from: 1, to: 2))
        let selected = try #require(MinimumSpanningForest(in: roads, vertices: [0, 1, 2], edges: [link], totalWeight: 1))
        #expect(neighbors(selected, of: 1) == [2])
        #expect(neighbors(selected, of: 2).isEmpty)
        let pair = try #require(MinimumSpanningTree(in: roads, vertices: [1, 2], edges: [link], totalWeight: 1))
        #expect(neighbors(pair, of: 1) == [2])
        #expect(neighbors(pair, of: 2).isEmpty)
    }

    @Test func indexedAdjacencyDoesNotReopenTheProviderAtTheCutoff() {
        var opened: [Int] = []
        let tree = LazyBinaryTree(root: 1) { n in
            opened.append(n)
            return (n * 2, n * 2 + 1)
        }.indexed(throughDepth: 1)
        #expect(neighbors(tree, of: 1) == [2, 3])
        #expect(neighbors(tree, of: 2).isEmpty)
        #expect(opened == [1])
    }

    @Test func aPrefixChecksOnlyTheEdgesItNeeds() {
        var checked: [Int] = []
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3)]).filterEdges { edge in
            checked.append(edge.destination)
            return edge.destination != 1
        }
        let row = graph.adjacentVertices(of: 0)
        #expect(checked.isEmpty)
        #expect(Array(row.prefix(1)) == [2])
        #expect(checked == [1, 2])
        #expect(Array(row) == [2, 3])
        #expect(checked == [1, 2, 1, 2, 3])
    }

    private final class Rows: IncidenceGraph, AdjacencyGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var reads: [Int] = []
        var cancelAt: Int?

        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [1, 2, 3, 4] : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            reads.append(edge)
            if edge == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
            return edge == 2 ? nil : edge
        }
    }

    @Test func aSearchTreeResolvesOnlyTheRequestedNeighbors() throws {
        let graph = Rows()
        let tree = try #require(graph.searchTree(from: 0, using: .bfs()))
        graph.reads = []
        let row = tree.adjacentVertices(of: 0)
        #expect(graph.reads.isEmpty)
        #expect(Array(row.prefix(1)) == [1])
        #expect(graph.reads == [1])
        #expect(neighbors(tree, of: 0) == [1, 3, 4])
        #expect(graph.reads == [1, 1, 3, 4])
    }

    @Test func eachCandidateResolvesItsDestinationOnce() {
        let graph = Rows()
        let visible = graph.filterVertices { $0 != 3 }
        #expect(neighbors(visible, of: 0) == [1, 4])
        #expect(graph.reads == [1, 2, 3, 4])
    }

    @Test func cancellationDiscardsTheInterruptedDestination() async {
        await Task {
            let graph = Rows()
            graph.cancelAt = 3
            var visits: [Int] = []
            let result: Void? = try? graph.withTaskCancellation { view in
                visits = Array(view.filterEdges { _ in true }.adjacentVertices(of: 0))
            }
            #expect(result == nil)
            #expect(visits == [1])
            #expect(graph.reads == [1, 2, 3])
        }.value
    }
}

extension ViewAdjacencyTests {
    @Test func genericNeighborQueriesCheckEachCandidateOnce() {
        let roads = WeightedGraph<Int, Int> {
            (0, 1, 7)
            (0, 1, 3)
            (0, 2, 4)
            (0, 0, 5)
            (2, 0, 1)
        }
        var checked: [Int] = []
        let view = roads.filterEdges { edge in
            checked.append(roads[edge])
            return roads[edge] != 3
        }

        func check<G: BidirectionalGraph & AdjacencyGraph>(_ graph: G) where G.VertexDescriptor == Int {
            checked = []
            let outgoing = graph.successors(of: 0)
            #expect(checked.isEmpty)
            #expect(Array(outgoing.prefix(2)) == [1, 2])
            #expect(checked == [7, 3, 4])
            checked = []
            #expect(Array(outgoing) == [1, 2, 0])
            #expect(checked == [7, 3, 4, 5])
            checked = []
            #expect(Array(graph.predecessors(of: 0)) == [0, 2])
            #expect(checked == [5, 1])
            checked = []
            #expect(neighbors(graph.reversed(), of: 1) == [0])
            #expect(checked == [7, 3])
        }
        check(view)
        check(view.induced(by: [0, 1, 2]))
        check(view.filterEdges { _ in true })
    }

    @Test func aFilteredPrefixLeavesTheRestOfASinglePassRowUnread() {
        struct Stream: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let input: AnySequence<Int>
            func outgoingEdges(of vertex: Int) -> AnySequence<Int> { input }
            func outDegree(of vertex: Int) -> Int { 4 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { edge }
        }
        var input = [1, 2, 3, 4].makeIterator()
        let graph = Stream(input: AnySequence { AnyIterator { input.next() } })
        var checked: [Int] = []
        let view = graph.filterEdges { edge in
            checked.append(edge)
            return edge.isMultiple(of: 2)
        }
        var cursor = view.successors(of: 0).makeIterator()
        #expect(cursor.next() == 2)
        #expect(checked == [1, 2])
        #expect(cursor.next() == 4)
        #expect(checked == [1, 2, 3, 4])
        #expect(cursor.next() == nil)
    }

    @Test func reusingAFilteredRowDoesNotReplaceClientEndpoints() {
        struct Shifted: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>
            let roads = InlineGraph(edges: [(0, 1), (0, 2)]).filterEdges { _ in true }

            func outgoingEdges(of vertex: Int) -> some Sequence<EdgeDescriptor> { roads.outgoingEdges(of: vertex) }
            func outDegree(of vertex: Int) -> Int { roads.outDegree(of: vertex) }
            func source(of edge: EdgeDescriptor) -> Int? { edge.source }
            func destination(of edge: EdgeDescriptor) -> Int? { edge.destination + 10 }
        }
        #expect(Array(Shifted().successors(of: 0)) == [11, 12])
    }
}

extension ViewAdjacencyTests {
    @Test func viewsDeriveNeighborsFromIncidencesAlone() {
        struct Roads: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let arcs = [(0, 1), (0, 2), (0, 1), (2, 0), (0, 0)]

            func outgoingEdges(of vertex: Int) -> [Int] { arcs.indices.filter { arcs[$0].0 == vertex } }
            func incomingEdges(of vertex: Int) -> [Int] { arcs.indices.filter { arcs[$0].1 == vertex } }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
        }

        let roads = Roads()
        #expect(neighbors(roads.filterEdges { $0 != 1 }, of: 0) == [1, 1, 0])
        #expect(neighbors(roads.induced(by: [0, 2]), of: 0) == [2, 0])
        #expect(neighbors(roads.retainingEdges([2, 1]), of: 0) == [2, 1])
        #expect(neighbors(roads.orderingOutgoingEdges(by: >), of: 0) == [0, 1, 2, 1])
        #expect(neighbors(roads.reversed(), of: 0) == [2, 0])
        #expect(neighbors(roads.undirected(), of: 0) == [1, 2, 1, 0, 2, 0])
    }

    @Test func mirroredNeighborsNeedOnlyBinaryForestCapabilities() {
        func children<G: BinaryForest>(_ graph: G, of vertex: G.VertexDescriptor) -> [G.VertexDescriptor] {
            neighbors(graph.mirrored(), of: vertex)
        }
        let tree = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }
        #expect(children(tree, of: 0) == [2, 1])
    }
}

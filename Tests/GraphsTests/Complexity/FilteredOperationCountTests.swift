import Graphs
import Testing

struct FilteredOperationCountTests {
    /// An edge list with one representative per pair and no vertex listing.
    /// Even offsets are representatives, odd offsets are reverse incidences.
    private struct Roads: UndirectedIncidenceGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let graph: CountedGraph

        init(_ roads: [(Int, Int)]) {
            let arcs = roads.flatMap { u, v in [(u, v), (v, u)] }
            graph = CountedGraph(vertices: roads.count + 1, arcs: arcs)
        }

        func edges() -> CountedSequence<Int> { CountedSequence(Array(stride(from: 0, to: graph.arcs.count, by: 2))) }
        var edgeCount: Int { graph.arcs.count / 2 }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
        func source(of edge: Int) -> Int? { graph.source(of: edge) }
        func destination(of edge: Int) -> Int? { graph.destination(of: edge) }
        func outDegree(of vertex: Int) -> Int { graph.outDegree(of: vertex) }
        func outgoingEdges(of vertex: Int) -> CountedSequence<Int> { graph.outgoingEdges(of: vertex) }
    }

    // Regression budget for hashable vertices. Two edges into the same
    // vertex are enough to expose a repeated scan of its outgoing row.
    @Test(arguments: [1, 2, 8, 64], [false, true])
    func symmetryScansEachDestinationOnce(size: Int, parallel: Bool) {
        let roads = Roads((1 ... size).map { (parallel ? 1 : $0, 0) })
        let reverse = roads.filterEdges { !$0.isMultiple(of: 2) }
        #expect(!reverse.exposesBothIncidences)
        #expect(roads.graph.edgePulls <= size)
        #expect(roads.graph.rows.count <= 1)
        #expect(Array(reverse.edges()) == (0 ..< size).map { $0 * 2 + 1 })
    }

    @Test(arguments: [1, 2, 128])
    func vertexFilterReadsOnlyTheFirstRetainedEdge(size: Int) {
        let roads = Roads((1 ... size).map { ($0, 0) })
        let view = roads.filterVertices { $0 <= 1 }
        #expect(view.exposesBothIncidences)
        #expect(Array(view.edges().prefix(1)) == [0])
        #expect(roads.graph.sources == [0])
        #expect(roads.graph.destinations == [0])
        #expect(roads.graph.rows.isEmpty)
    }

    @Test(arguments: [2, 128])
    func oneSplitPairProvesAsymmetryButCountingStillVisitsEveryPair(size: Int) throws {
        var roads = WeightedGraph<Int, Int>()
        for vertex in 0 ... size { roads.addVertex(vertex) }
        for vertex in 1 ... size { roads.addEdge(from: 0, to: vertex, value: vertex) }
        let first = try #require(roads.edges().first)
        var reads = 0
        let view = roads.undirected().filterEdges { edge in
            reads += 1
            return edge.base != first || !edge.flipped
        }
        #expect(!view.exposesBothIncidences)
        #expect(reads == 2)

        reads = 0
        #expect(view.edgeCount == 2 * size - 1)
        #expect(reads == 2 * size)
        #expect(Array(view.edges()).count == 2 * size - 1)
    }

    @Test func onlyVisibleSplitsChangeHowParallelEdgesAndLoopsAreCounted() {
        let roads = WeightedGraph<Int, Int> {
            (0, 1, 0)
            (0, 1, 1)
            (1, 1, 2)
            (1, 2, 3)
        }
        let edges = Array(roads.edges())
        #expect(edges.count == 4)
        let visible = edges.filter { roads[$0] != 3 }

        // Two bits per road select neither direction, one direction, or both.
        for mask in 0 ..< 256 {
            func directions(_ id: Int) -> Int { (mask >> (2 * id)) & 3 }
            let split = edges.firstIndex { roads[$0] != 3 && directions(roads[$0]).nonzeroBitCount == 1 }
            let count = visible.reduce(0) { total, edge in
                let kept = directions(roads[edge]).nonzeroBitCount
                return total + (split == nil ? min(1, kept) : kept)
            }
            var reads = 0
            let local = roads.undirected().filterEdges { edge in
                reads += 1
                return directions(roads[edge.base]) & (edge.flipped ? 2 : 1) != 0
            }.filterVertices { $0 != 2 }
            #expect(local.exposesBothIncidences == (split == nil), "mask \(mask)")
            #expect(reads == 2 * (split.map { $0 + 1 } ?? edges.count), "mask \(mask)")
            reads = 0
            #expect(local.edgeCount == count, "mask \(mask)")
            #expect(reads == 2 * edges.count, "mask \(mask)")
            #expect(Array(local.edges()).count == count, "mask \(mask)")
        }
    }

    @Test func preservesLoopsAndPairsWhenBothEndpointsHaveRows() {
        let roads = Roads([(0, 1), (1, 0), (1, 1)])
        #expect(roads.filterEdges { _ in true }.exposesBothIncidences)
        let split = roads.filterEdges { $0 != 4 }
        #expect(!split.exposesBothIncidences)
        #expect(Array(split.edges()).sorted() == [0, 1, 2, 3, 5])
    }
}

extension FilteredOperationCountTests {
    @Test func undirectedDegreeReusesRowsRetainedBySymmetryChecks() {
        let roads = Roads([(0, 1), (0, 1), (0, 2)])
        var tested: [Int] = []
        let view = roads.filterEdges { edge in
            tested.append(edge)
            return edge < 4
        }
        #expect(view.outDegree(of: 0) == 2)
        #expect(tested == [0, 2, 4])
        #expect(roads.graph.rows == [0])

        #expect(view.exposesBothIncidences)
        #expect(view.outDegree(of: 0) == 2)
        let reads = roads.graph.rows
        tested.removeAll()
        #expect(view.outDegree(of: 0) == 2)
        #expect(tested == [0, 2, 4])
        #expect(roads.graph.rows == reads)
    }

    @Test(arguments: [false, true])
    func degreeChecksEachIncidenceOnceInRowOrder(incoming: Bool) {
        let arcs = [1, 2, 1, 0].map { incoming ? ($0, 0) : (0, $0) }
        let graph = CountedGraph(vertices: 3, arcs: arcs)
        var tested: [Int] = []
        let view = FilteredGraphView(
            base: graph,
            includeVertex: { $0 != 2 },
            includeEdge: { edge in
                tested.append(edge)
                return edge != 0
            }
        )

        let degree = incoming ? view.inDegree(of: 0) : view.outDegree(of: 0)
        #expect(degree == 2)
        #expect(tested == [0, 1, 2, 3])
        #expect(graph.rows == (incoming ? [] : [0]))
        #expect(graph.incomingRows == (incoming ? [0] : []))
        #expect(graph.sources == (incoming ? [1, 2, 3] : []))
        #expect(graph.destinations == (incoming ? [] : [1, 2, 3]))
        #expect(graph.localOnly)
    }

    // Regression budget for excluded vertices. Their rows are known to be
    // empty even when the underlying provider has infinitely many incidences.
    @Test(arguments: [1, 2, 128])
    func hiddenVertexNeverRequestsItsBaseRows(size: Int) {
        let graph = CountedGraph(vertices: 2, arcs: Array(repeating: (1, 1), count: size))
        let filtered = graph.filterVertices { $0 == 0 }
        #expect(filtered.outDegree(of: 1) == 0)
        #expect(filtered.inDegree(of: 1) == 0)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
        #expect(graph.localOnly)

        let selection = CountedSequence([0, 0])
        let induced = graph.reversed().induced(by: selection)
        #expect(selection.consumedOnce)
        #expect(graph.listings.count == 1 && graph.listings.first?.pulls == 1)
        #expect(Array(induced.outgoingEdges(of: 1)).isEmpty)
        #expect(Array(induced.incomingEdges(of: 1)).isEmpty)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
    }

    enum CancellationScope: CaseIterable {
        case plain, beforeFilters, afterFilters, betweenFilters
    }

    @Test(arguments: [false, true], CancellationScope.allCases)
    func chainedFiltersReuseTheFarEndpoint(incoming: Bool, scope: CancellationScope) throws {
        let arcs = [2, 1, 1, 3, 0].map { incoming ? ($0, 0) : (0, $0) }
        let graph = CountedGraph(vertices: 4, arcs: arcs)
        var tested: [Int] = []
        func include(_ edge: Int) -> Bool {
            tested.append(edge)
            return edge != 0
        }

        func check(_ neighbors: some Sequence<Int>) {
            var iterator = neighbors.makeIterator()
            #expect(tested.isEmpty)
            #expect(iterator.next() == 1)
            #expect(tested == [0, 1])
            #expect(graph.sources == [0, 1] && graph.destinations == [0, 1])
            #expect(iterator.next() == 1)
            #expect(iterator.next() == 0)
            #expect(iterator.next() == nil)
            #expect(tested == [0, 1, 2, 3, 4])
            #expect(graph.sources == tested && graph.destinations == tested)
        }

        func read<G: BidirectionalGraph>(_ view: G) where G.VertexDescriptor == Int {
            if incoming {
                check(view.predecessors(of: 0))
            } else {
                check(view.successors(of: 0))
            }
        }

        switch scope {
            case .plain:
                read(graph.filterVertices { _ in true }.filterEdges(where: include).filterVertices { $0 != 3 })
            case .beforeFilters:
                try graph.withTaskCancellation { checked in
                    read(checked.filterVertices { _ in true }.filterEdges(where: include).filterVertices { $0 != 3 })
                }
            case .afterFilters:
                let view = graph.filterVertices { _ in true }.filterEdges(where: include).filterVertices { $0 != 3 }
                try view.withTaskCancellation { read($0) }
            case .betweenFilters:
                let view = graph.filterVertices { _ in true }.filterEdges(where: include)
                try view.withTaskCancellation { read($0.filterVertices { $0 != 3 }) }
        }
    }

    @Test func incomingFilterKeepsVisibleSourcesAndParallelEdges() {
        let graph = CountedGraph(vertices: 3, arcs: [(1, 0), (2, 0), (1, 0), (0, 0)])
        let filtered = graph.filterVertices { $0 != 2 }.filterEdges { $0 != 3 }
        #expect(Array(filtered.incomingEdges(of: 0)) == [0, 2])
        #expect(graph.incomingRows == [0] && graph.rows.isEmpty)
        #expect(graph.incomingSequences.first?.consumedOnce == true)
    }
}

extension FilteredOperationCountTests {
    @Test(arguments: [1, 2, 8, 32, 128], [false, true])
    func vertexChecksGrowLinearlyWithFilterDepth(depth: Int, combined: Bool) {
        let input = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges()
        let edge = SimpleEdge(source: 0, destination: 1)
        var vertices = 0
        var edges = 0
        func keep(_ vertex: Int) -> Bool {
            vertices += 1
            return true
        }
        func allow(_ edge: SimpleEdge<Int>) -> Bool {
            edges += 1
            return true
        }
        var view = input.filterVertices { _ in true }
        for _ in 0 ..< depth {
            view =
                combined
                ? view.filtered(includeVertex: keep, includeEdge: allow)
                : view.filterVertices(where: keep).filterEdges(where: allow)
        }
        #expect(vertices == 0 && edges == 0)

        // At most one check per endpoint per rule. Row access can also
        // reject its origin up front, and lookup can reject both endpoints.
        func check(_ result: @autoclosure () -> Bool, extra: Int = 0) {
            vertices = 0
            edges = 0
            #expect(result())
            #expect(edges == depth)
            #expect(vertices <= (2 + extra) * depth)
        }
        check(view.destination(of: edge) == 1)
        check(Array(view.edges()) == [edge])
        check(Array(view.outgoingEdges(of: 0)) == [edge], extra: 1)
        check(Array(view.incomingEdges(of: 1)) == [edge], extra: 1)
        check(view.edge(from: 0, to: 1) == edge, extra: 2)
    }
}

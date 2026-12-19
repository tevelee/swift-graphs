import Graphs
import Testing

@Test func chainedFiltersKeepOneBaseAndPreserveVisibleParallelEdges() throws {
    typealias Roads = WeightedGraph<Int, UInt>
    let roads = Roads {
        (0, 1, 5)
        (0, 1, 2)
        (1, 2, 1)
        (1, 3, 7)
    }
    let fare = CostDefinition<Roads, UInt>.value
    var priced: [UInt] = []
    let visible = roads.filterVertices { $0 != 3 }.filterEdges { edge in
        priced.append(roads[edge])
        return roads[edge] < 5
    }.filterVertices { $0 != 2 }
    let flat: FilteredGraphView<Roads> = visible
    #expect(Array(flat.vertices()) == [0, 1])
    let edges = Array(flat.edges())
    #expect(!priced.contains(7))
    let edge = try #require(edges.first)
    #expect(edges.count == 1)
    #expect(flat.costFromBase(fare).costToExplore(edge, flat) == 2)
    #expect(flat.base.edgeCount == 4)
    #expect(Array(flat.outgoingEdges(of: 0)) == edges)
    #expect(Array(flat.incomingEdges(of: 1)) == edges)
    let nested: FilteredGraphView<FilteredGraphView<Roads>> = roads.filterVertices { $0 != 3 }.filterEdges { _ in true }
    #expect(nested.edgeCount == 3)
}

@Test func chainedEdgeFiltersShortCircuitAndKeepTheOriginalBase() {
    let graph = InlineGraph(edges: [(0, 1), (1, 0), (1, 2)])
    var checked: [Int] = []
    let both = graph.filterEdges { $0.source == 1 }.filterEdges {
        checked.append($0.destination)
        return $0.destination == 2
    }
    #expect(both.base.edgeCount == 3)
    #expect(both.edges().map(\.destination) == [2])
    #expect(checked == [0, 2])
}

@Test func combinedFiltersOnlyEvaluateEdgesFromThePreviousView() {
    typealias Roads = WeightedGraph<Int, UInt>
    let roads = Roads {
        (0, 1, 2)
        (0, 1, 3)
        (0, 2, 5)
        (2, 1, 7)
        (1, 0, 11)
    }
    let previous = roads.filtered(includeVertex: { $0 != 2 }, includeEdge: { roads[$0] != 11 })
    var reads: [UInt] = []
    let visible: FilteredGraphView<Roads> = previous.filtered(
        includeVertex: { $0 != 3 },
        includeEdge: { edge in
            reads.append(roads[edge])
            return roads[edge] == 3
        }
    )
    #expect(reads.isEmpty)
    #expect(visible.edges().map { roads[$0] } == [3])
    #expect(reads == [2, 3])
    reads.removeAll()
    #expect(visible.outgoingEdges(of: 0).map { roads[$0] } == [3])
    #expect(reads == [2, 3])
    reads.removeAll()
    #expect(visible.incomingEdges(of: 1).map { roads[$0] } == [3])
    #expect(reads == [2, 3])
}

@Test(arguments: 1 ... 9)
func chainedEndpointChecksStopAtTheCancellingRule(stop: Int) async {
    await Task {
        let input = InlineGraph(edges: [(0, 1)])
        var calls = 0
        func keep() -> Bool {
            calls += 1
            if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }
        let completed = try? input.withTaskCancellation { graph in
            let view = graph.filterVertices { _ in keep() }.filterEdges { _ in keep() }
                .filtered(includeVertex: { _ in keep() }, includeEdge: { _ in keep() })
                .filterVertices { _ in keep() }
            let target = view.destination(of: SimpleEdge(source: 0, destination: 1))
            #expect(target == (stop <= 8 ? nil : 1))
            return true
        }
        // Three vertex rules on two endpoints, plus two edge rules.
        #expect(completed == (stop <= 8 ? nil : true))
        #expect(calls == min(stop, 8))
    }.value
}

@Test func endpointQueriesApplyOnlyTheRemainingVertexRule() throws {
    let graph = InlineGraph(edges: [(0, 1)])
    let edge = try #require(graph.edges().first { _ in true })
    var checks: [Int] = []
    let retained = graph.filterVertices {
        checks.append($0)
        return true
    }.filterEdges { _ in true }
    #expect(retained.destination(of: edge) == 1)
    #expect(checks == [0, 1])

    checks.removeAll()
    let narrower = retained.filterVertices { $0 != 1 }
    #expect(narrower.source(of: edge) == nil)
    #expect(checks == [0, 1])
}

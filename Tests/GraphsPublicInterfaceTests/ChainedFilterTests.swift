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

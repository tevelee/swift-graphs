import Graphs

func composedViews() {
    typealias Roads = WeightedGraph<Int, Int>
    let roads = Roads {
        (0, 1, 5)
        (1, 0, 9)
        (0, 1, 2)
        (0, 2, 1)
        (0, 3, 3)
    }
    #if !CORE
        let line = InlineGraph(edges: [(0, 1)])
        precondition(line.cartesianProduct(with: line).outDegree(of: Pair(0, 0)) == 2)
        precondition(line.tensorProduct(with: line).outDegree(of: Pair(0, 0)) == 1)
        precondition(line.strongProduct(with: line).outDegree(of: Pair(0, 0)) == 3)
        precondition(line.lexicographicProduct(with: line).outDegree(of: Pair(0, 0)) == 3)
    #endif
    typealias Select = (@escaping (Int) -> Bool, @escaping (Roads.EdgeDescriptor) -> Bool) -> FilteredGraphView<Roads>
    #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
        let select: Select = roads.filtered
    #else
        let select: Select = roads.filter
    #endif
    let visible = select({ $0 != 3 }, { roads[$0] < 5 })
    #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
        let narrow: Select = visible.filtered
    #else
        let narrow: Select = visible.filter
    #endif
    precondition(visible.outDegree(of: 0) == 2)
    precondition(narrow({ $0 != 2 }, { _ in true }).outDegree(of: 0) == 1)
    #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
        let open = roads.filtered(includeVertex: { $0 != 1 }).filtered()
        let cheap = open.filtered(includeEdge: { roads[$0] < 2 })
    #else
        let open = roads.filterVertices { $0 != 1 }
        let cheap = open.filterEdges { roads[$0] < 2 }
        let rule: ((Roads.EdgeDescriptor) -> Bool)? = nil
        precondition(open.filter(vertices: { _ in true }, edges: rule).outDegree(of: 0) == 2)
    #endif
    precondition(open.outDegree(of: 0) == 2)
    precondition(cheap.outDegree(of: 0) == 1)

    let undirected = roads.undirected()
    let projected: CostDefinition<UndirectedGraphView<Roads>, Int> = undirected.costFromBase(.value)
    let edge = undirected.outgoingEdges(of: 1).first { _ in true }!
    precondition(projected.costToExplore(edge, undirected) == roads[edge.base])

    #if !RELEASED_0_12_0
        func baseCost<View: EdgeProjectingGraph>(_ view: View, _ edge: View.EdgeDescriptor) -> Int
        where View.BaseGraph == Roads {
            view.base[view.baseEdge(for: edge)]
        }
        enum Toll: EdgeProperty { static let defaultValue = 0 }
        let annotated = roads.withEdgeProperty(for: Toll.self) { _, _ in 1 }
        precondition(baseCost(annotated, edge.base) == roads[edge.base])

        func tollAndFare<G: EdgePropertyGraph & EdgeValuedGraph>(_ graph: G, _ edge: G.EdgeDescriptor) -> (Int, G.Payload) {
            let properties: G.EdgeProperties = graph[edge]
            let fare = graph.costs(.value)[edge]
            return (properties[Toll.self], fare)
        }
        let (toll, fare) = tollAndFare(annotated, edge.base)
        precondition(toll == 1 && fare == roads[edge.base])
    #endif

    #if !RELEASED_0_12_0
        func neighbors<G: AdjacencyGraph>(_ graph: G) -> [Int] where G.VertexDescriptor == Int {
            let row: G.AdjacentVertices = graph.adjacentVertices(of: 0)
            return Array(row)
        }
        let first = roads.edge(from: 0, to: 1)!
        precondition(neighbors(roads.filterEdges { roads[$0] < 4 }) == [1, 2, 3])
        precondition(neighbors(roads.induced(by: [0, 1])) == [1, 1])
        precondition(neighbors(roads.retainingEdges([first])) == [1])
        precondition(neighbors(roads.orderingOutgoingEdges { roads[$0] < roads[$1] }) == [2, 1, 3, 1])
        precondition(neighbors(roads.reversed()) == [1])
        precondition(neighbors(undirected) == [1, 1, 2, 3, 1])
        let tree = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }.memoized()
        precondition(neighbors(tree.mirrored()) == [2, 1])
    #endif

    let view = roads.undirected()
        .filterEdges { roads[$0.base] > 1 }
        .induced(by: [0, 1, 2])
        .reversed()
        .orderingOutgoingEdges { roads[$0.base] < roads[$1.base] }
        .memoized(capacity: 1)

    func check<G: BidirectionalGraph & EdgeLookupGraph & UndirectedIncidenceGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.EdgeIdentity == Roads.EdgeDescriptor {
        let first = graph.edge(from: 0, to: 1)!
        precondition(graph.source(of: first) == 0 && graph.destination(of: first) == 1)
        let outgoing = graph.outgoingEdges(of: 0).map { graph.edgeIdentity(of: $0) }
        let incoming = graph.incomingEdges(of: 1).map { graph.edgeIdentity(of: $0) }
        precondition(outgoing.map { roads[$0] } == [2, 5, 9])
        precondition(graph.edgeIdentity(of: first) == outgoing.first)
        #if !RELEASED_0_12_0
            let matches = graph.edges(from: 0, to: 1)
            precondition(matches.map { graph.edgeIdentity(of: $0) } == outgoing)
        #endif
        precondition(incoming.count == outgoing.count && Set(incoming) == Set(outgoing))
    }

    check(view)
    view.invalidate()
    check(view)
    print("Verified \(#function)")
}

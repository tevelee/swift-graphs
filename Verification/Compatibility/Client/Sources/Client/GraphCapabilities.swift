import Graphs

/// Constrains each capability to integer vertices in a `where` clause, which both releases accept.
func graphCapabilities() {
    func places<G: VertexListGraph>(_ graph: G) -> [Int] where G.VertexDescriptor == Int { Array(graph.vertices()) }
    func roads<G: EdgeListGraph>(_ graph: G) -> Int where G.VertexDescriptor == Int { graph.edgeCount }
    func arrivals<G: BidirectionalGraph>(_ graph: G) -> Int where G.VertexDescriptor == Int { graph.inDegree(of: 1) }
    func grow<G: MutableGraph & PropertyGraph>(_ graph: inout G) -> G.EdgeDescriptor? {
        let start = graph.addVertex()
        let end = graph.addVertex()
        return graph.addEdge(from: start, to: end)
    }

    func value<G: EdgeValuedGraph>(_ edge: G.EdgeDescriptor, in graph: G) -> G.Payload
    where G.VertexDescriptor == Int, G.EdgeDescriptor == KeyedEdge<Int> {
        graph[edge]
    }

    func empty<G: RandomGraphConstructible>(_ type: G.Type) -> G {
        type.init()
    }

    let network = WeightedGraph<Int, Int> { (0, 1, 5) }
    #if !FULL
        // The disabled strategy cannot be instantiated. Check its conformance through its type.
        func requireOrdering<Order: VertexOrderingAlgorithm>(_: Order.Type, for _: Order.Graph) {}
        requireOrdering(DisabledAlgorithm<WeightedGraph<Int, Int>, Never>.self, for: network)
        #if !RELEASED_0_14_0
            let outgoing = InlineGraph(edges: [(0, 1)])
            requireOrdering(DisabledAlgorithm<InlineGraph<Int, SimpleEdge<Int>>, Never>.self, for: outgoing)
        #endif
    #endif
    let road = network.edge(from: 0, to: 1)!
    precondition(value(road, in: network) == 5 && value(road, in: network.reversed()) == 5)
    precondition(places(network) == [0, 1] && roads(network) == 1 && arrivals(network) == 1)
    var list = empty(AdjacencyList.self)
    precondition(grow(&list) != nil && list.vertexCount == 2)
    var matrix = empty(AdjacencyMatrix.self)
    let places = (matrix.addVertex(), matrix.addVertex())
    precondition(matrix.addEdge(from: places.0, to: places.1) != nil)
    #if FULL
        var shifts = BipartiteAdjacencyList()
        let turns = (shifts.addVertex(), shifts.addVertex(to: .right))
        shifts.addEdge(from: turns.0, to: turns.1)
        precondition(shifts.vertexCount == 2 && shifts.edgeCount == 1)
    #endif
    print("Verified \(#function)")
}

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
    #if !CORE
        typealias Network = WeightedGraph<Int, Int>
        let weight = CostDefinition<Network, UInt>.uniform(1)
        let index: ContractionHierarchy<Network, UInt> = network.contractionHierarchy(weight: weight)
        let saved = ContractionHierarchy.restore(from: index.snapshot(), graph: network, weight: weight)
        let strategy = ContractionHierarchyShortestPath<Network, UInt>(weight: weight)
        precondition(saved.shortestDistance(from: 0, to: 1) == 1)
        precondition(saved.shortestDistance(from: 1, to: 0) == nil)
        precondition(network.shortestPath(from: 0, to: 1, using: strategy)?.vertices == [0, 1])
    #endif
    #if FULL
        var shifts = BipartiteAdjacencyList()
        let turns = (shifts.addVertex(), shifts.addVertex(to: .right))
        shifts.addEdge(from: turns.0, to: turns.1)
        precondition(shifts.vertexCount == 2 && shifts.edgeCount == 1)
    #endif
    print("Verified \(#function)")
}

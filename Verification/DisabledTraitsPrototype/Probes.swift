import Graphs

let graph = InlineGraph(edges: [(0, 1)])
_ = graph.allPaths(from: 0, to: 1, using: .dfs(maxLength: 4))
_ = graph.allPaths(from: 0, to: 1, using: .depthFirst())
_ = graph.allShortestPaths(from: 0, until: { $0 == 1 }, weight: .unit)
_ = AdjacencyList.randomGraph(vertexCount: 8, using: .independentEdges { _, _ in 0.3 })

func outgoing<G: IncidenceGraph & VertexListGraph>(_ graph: G, map: inout some MutablePropertyMap<G.VertexDescriptor, Int?>)
where G.VertexDescriptor: Hashable {
    _ = graph.coloring(storingIn: &map)
    _ = graph.labelWeaklyConnectedComponents(storingIn: &map)
}

func incoming<G: BidirectionalGraph & VertexListGraph>(_ graph: G, map: inout some MutablePropertyMap<G.VertexDescriptor, Int?>) {
    _ = graph.coloring(storingIn: &map)
    _ = graph.labelWeaklyConnectedComponents(storingIn: &map)
}

func components<G: BidirectionalGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
    _ = graph.stronglyConnectedComponents()
}

func flow<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(
    _ graph: G,
    source: G.VertexDescriptor,
    sink: G.VertexDescriptor,
    map: inout some MutablePropertyMap<G.EdgeDescriptor, Int>
) where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    _ = graph.maximumFlow(from: source, to: sink, capacity: .uniform(1), storingEdgeFlowsIn: &map)
}

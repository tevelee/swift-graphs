
func route<G: IncidenceGraph>(
    in graph: G,
    from start: G.VertexDescriptor,
    to goal: G.VertexDescriptor,
    weight: CostDefinition<G, UInt>
) -> [G.VertexDescriptor]? where G.VertexDescriptor: Hashable {
    graph.shortestPath(from: start, to: goal, using: .dijkstra(weight: weight))?.vertices
}

let genericPath = route(in: routes, from: "A", to: "C", weight: .value)
precondition(genericPath == path?.vertices)

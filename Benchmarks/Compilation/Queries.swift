func departure<G: IncidenceGraph>(
    in graph: G, from stations: [G.VertexDescriptor], to stop: G.VertexDescriptor
) -> G.VertexDescriptor? where G.VertexDescriptor: Hashable {
    graph.fromAnyOf(stations).shortestPath(to: stop)?.source
}

func hubs<G: IncidenceGraph & VertexListGraph>(in graph: G) -> Set<G.VertexDescriptor>
where G.VertexDescriptor: Hashable {
    graph.distanceMetrics.eccentricities(using: .bfs()).center
}

func capacity<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(
    in graph: G, from source: G.VertexDescriptor, to sink: G.VertexDescriptor
) -> Int where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    graph.flow(from: source, to: sink).maximum(capacity: .uniform(3)).flowValue
}

precondition(departure(in: routes, from: ["C", "A"], to: "B") == "A")
precondition(hubs(in: routes) == ["A"])
precondition(capacity(in: routes, from: "A", to: "C") == 6)

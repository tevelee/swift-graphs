import Graphs

private struct Network<Stop: Hashable>: IncidenceGraph {
    typealias VertexDescriptor = Stop
    typealias EdgeDescriptor = SimpleEdge<Stop>
    let connections: [Stop: [Stop]]

    func outgoingEdges(of vertex: Stop) -> [EdgeDescriptor] {
        connections[vertex, default: []].map { SimpleEdge(source: vertex, destination: $0) }
    }

    func outDegree(of vertex: Stop) -> Int { connections[vertex, default: []].count }
    func source(of edge: EdgeDescriptor) -> Stop? { edge.source }
    func destination(of edge: EdgeDescriptor) -> Stop? { edge.destination }
}

private struct Distances<Key: Hashable>: MutablePropertyMap {
    private var values: [Key: Int] = [:]
    subscript(key: Key) -> Int? {
        get { values[key] }
        set { values[key] = newValue }
    }
}

private struct OneHop<G: IncidenceGraph>: ShortestDistancesAlgorithm {
    typealias Graph = G
    typealias Distance = Int
    typealias Event = G.VertexDescriptor

    func shortestDistances<Map: MutablePropertyMap<Event, Int?>>(
        from source: Event,
        in graph: G,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map {
        var result = emptyMap
        _ = shortestDistances(from: source, in: graph, storingIn: &result, observation: observation)
        return result
    }

    func shortestDistances<Map: MutablePropertyMap<Event, Int?>>(
        from source: Event,
        in graph: G,
        storingIn result: inout Map,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        result[source] = 0
        for vertex in graph.successors(of: source) where result[vertex] == nil {
            result[vertex] = 1
            observation?.receive(vertex)
        }
        return true
    }
}

// These projections are available even when generic callers cannot
// require equality or hashing on either descriptor.
private func route<Vertex, Edge>(
    _ visit: some SearchTreeVisit<Vertex, Edge>,
    in graph: some IncidenceGraph<Vertex, Edge>
) -> (vertices: [Vertex], edges: [Edge], arrivals: [(vertex: Vertex, edge: Edge)]) {
    (visit.vertices(in: graph), visit.edges(in: graph), arrivals(visit.path(in: graph)))
}

func customGraph() {
    let graph = Network(connections: ["A": ["A", "B", "B"], "B": ["C"]])
    var reached: [String] = []
    var costs = Distances<String>()
    let complete = graph.shortestDistances(
        from: "A",
        storingIn: &costs,
        using: OneHop().observing { reached.append($0) }
    )
    precondition(complete && reached == ["B"])
    precondition([costs["A"], costs["B"], costs["C"]] == [0, 1, nil])
    precondition(graph.shortestPath(from: "A", to: "C", using: .bfs())?.vertices == ["A", "B", "C"])
    guard let visit = graph.search(from: "A", using: .bfs()).first(where: { $0.currentVertex == "C" }) else {
        preconditionFailure("Missing visit to C")
    }
    let path = route(visit, in: graph)
    precondition(path.vertices == ["A", "B", "C"])
    precondition(path.edges.map(\.source) == ["A", "B"])
    precondition(path.edges.map(\.destination) == ["B", "C"])
    precondition(path.arrivals.map(\.vertex) == ["B", "C"])
    precondition(path.arrivals.map(\.edge) == path.edges)
    print("Verified \(#function)")
}

// Supply only the two position queries required by the original protocol.
private struct Branches: BinaryIncidenceGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = SimpleEdge<Int>

    func leftEdge(of vertex: Int) -> EdgeDescriptor? {
        vertex == 1 ? SimpleEdge(source: 1, destination: 2) : nil
    }

    func rightEdge(of vertex: Int) -> EdgeDescriptor? {
        vertex == 0 ? SimpleEdge(source: 0, destination: 1) : nil
    }

    func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
        [leftEdge(of: vertex), rightEdge(of: vertex)].compactMap { $0 }
    }

    func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
    func source(of edge: EdgeDescriptor) -> Int? { edge.source }
    func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
}

func customBinaryGraph() throws {
    let graph = Branches()
    precondition(graph.leftNeighbor(of: 0) == nil && graph.rightNeighbor(of: 0) == 1)
    let order = try graph.withTaskCancellation { view in
        view.traverse(from: 0, using: .dfs(order: .inorder)).vertices
    }
    precondition(order == [0, 2, 1])
    print("Verified \(#function)")
}

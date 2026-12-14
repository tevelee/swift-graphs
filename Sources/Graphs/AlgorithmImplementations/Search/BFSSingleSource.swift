/// Compatibility name for a BFS configured to save paths.
public typealias BreadthFirstPaths<Graph: IncidenceGraph & VertexListGraph> = BFSSearch<Graph> where Graph.VertexDescriptor: Hashable

extension BFSSearch: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph {
    /// Hop counts in a saved breadth-first tree.
    public typealias Weight = Int

    /// Records hop counts and predecessor edges, including infinite distances for unreachable vertices.
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    )
        -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int>
    {
        var distances = Dictionary(uniqueKeysWithValues: graph.vertices().lazy.map { ($0, Cost<Int>.infinite) })
        var predecessors: [Graph.VertexDescriptor: Graph.EdgeDescriptor?] = [:]
        for visit in search(from: source, in: graph, observation: observation) {
            distances[visit.currentVertex] = .finite(Int(visit.depth()))
            predecessors[visit.currentVertex] = visit.predecessorEdge(of: visit.currentVertex)
        }
        return .init(source: source, distances: distances, predecessors: predecessors, hasNegativeCycle: false)
    }
}
extension BFSSearch where Graph: VertexListGraph {
    /// Compatibility spelling. Pass the configured BFS directly to `shortestPaths(from:using:)`.
    public func singleSource() -> BreadthFirstPaths<Graph> { self }
}

extension SingleSourceShortestPathAlgorithm {
    /// Saves hop counts and predecessor edges with `graph.shortestPaths(from: start, using: .bfs())`.
    @_disfavoredOverload
    public static func bfs<Graph: VertexListGraph>() -> Self where Self == BFSSearch<Graph> {
        .init()
    }
}

/// Saves the tree selected by a configured breadth-first search.
public struct BreadthFirstPaths<Graph: IncidenceGraph & VertexListGraph>: SingleSourceShortestPathAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Event = BFSSearch<Graph>.Event
    public typealias Weight = Int
    fileprivate let base: BFSSearch<Graph>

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
        for visit in base.search(from: source, in: graph, observation: observation) {
            distances[visit.currentVertex] = .finite(Int(visit.depth()))
            predecessors[visit.currentVertex] = visit.predecessorEdge(of: visit.currentVertex)
        }
        return .init(source: source, distances: distances, predecessors: predecessors, hasNegativeCycle: false)
    }
}
extension BFSSearch where Graph: VertexListGraph {
    /// Saves paths to every reachable vertex using this search's traversal policy.
    public func singleSource() -> BreadthFirstPaths<Graph> { .init(base: self) }
}

extension SingleSourceShortestPathAlgorithm {
    /// Saves hop counts and predecessor edges with `graph.shortestPaths(from: start, using: .bfs())`.
    /// For an existing BFS with a traversal policy, pass `search.singleSource()`.
    public static func bfs<Graph>() -> Self where Self == BreadthFirstPaths<Graph> {
        BFSSearch<Graph>().singleSource()
    }
}

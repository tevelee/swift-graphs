/// A snapshot with a route to the current vertex. That route can change on a later
/// visit. Only a SettledVisit promises a final distance.
public protocol SearchTreeVisit<Vertex, Edge> {
    /// Vertex descriptor of the searched graph.
    associatedtype Vertex
    /// Edge descriptor of the searched graph.
    associatedtype Edge
    /// Starting vertex of the current route.
    var source: Vertex { get }
    /// Vertex represented by this visit.
    var currentVertex: Vertex { get }
    /// Whether a route to this vertex has been found so far.
    func hasPath(to vertex: Vertex) -> Bool
    /// Incoming edge in the search tree, or nil for a root or undiscovered vertex.
    func predecessorEdge(of vertex: Vertex) -> Edge?
    /// Parent in the search tree, or nil for a root or undiscovered vertex.
    func predecessor(of vertex: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Vertex?
    /// Vertices along the route, including the source.
    func vertices(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [Vertex]
    /// Edges along the route, in travel order.
    func edges(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [Edge]
    /// Arrivals along the route, excluding the source.
    func path(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [(vertex: Vertex, edge: Edge)]
}

extension SearchTreeVisit {
    /// Parent of the current vertex. Use predecessor(of:in:) if the vertex may be a root.
    /// - Precondition: The current vertex has a predecessor.
    @inlinable public func predecessor(in graph: some IncidenceGraph<Vertex, Edge>) -> Vertex {
        predecessor(of: currentVertex, in: graph).unwrap(orReport: "The current vertex has no predecessor")
    }

    /// Incoming tree edge. Use predecessorEdge(of:) if the vertex may be a root.
    /// - Precondition: The current vertex has a predecessor.
    @inlinable public func predecessorEdge() -> Edge {
        predecessorEdge(of: currentVertex).unwrap(orReport: "The current vertex has no predecessor edge")
    }

    /// Vertices from the source through the current vertex.
    @inlinable public func vertices(in graph: some IncidenceGraph<Vertex, Edge>) -> [Vertex] {
        vertices(to: currentVertex, in: graph)
    }

    /// Edges on the route to the current vertex.
    @inlinable public func edges(in graph: some IncidenceGraph<Vertex, Edge>) -> [Edge] {
        edges(to: currentVertex, in: graph)
    }

    /// Arrivals on the route to the current vertex.
    @inlinable public func path(in graph: some IncidenceGraph<Vertex, Edge>) -> [(vertex: Vertex, edge: Edge)] {
        path(to: currentVertex, in: graph)
    }
}

extension BreadthFirstSearch.Result: SearchTreeVisit {}
extension DepthFirstSearch.Result: SearchTreeVisit {
    /// Whether DFS has discovered the vertex at this point in the search.
    public func hasPath(to vertex: Vertex) -> Bool { depth(of: vertex) != nil }
}
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension Dijkstra.Result: SearchTreeVisit {}
    extension AStar.Result: SearchTreeVisit {}
#endif

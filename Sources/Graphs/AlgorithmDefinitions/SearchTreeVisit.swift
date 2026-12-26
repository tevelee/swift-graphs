/// A snapshot with a route to the current vertex. That route can change on a later
/// visit. Only a SettledVisit promises a final distance.
///
/// Predecessors must form a finite chain ending at the source. When vertices
/// support equality, route queries find no route for cycles, broken links or a
/// chain ending at a different root. ``path(in:)`` then returns nil, and
/// ``vertices(in:)`` and ``edges(in:)`` return an empty array.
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

}

extension SearchTreeVisit {
    // Custom visits can use descriptors without equality. Resolve the
    // comparison once per projection without constraining the protocol.
    @inlinable
    var vertexEquality: ((Vertex, Vertex) -> Bool)? {
        func comparison<V: Equatable>(_: V.Type) -> ((Vertex, Vertex) -> Bool)? {
            let equal: (V, V) -> Bool = (==)
            return equal as? ((Vertex, Vertex) -> Bool)
        }
        guard let type = Vertex.self as? any Equatable.Type else { return nil }
        return comparison(type)
    }

    /// Parent of the current vertex, or nil at the start of the search or on cancellation.
    @inlinable public func predecessor(in graph: some IncidenceGraph<Vertex, Edge>) -> Vertex? {
        let cancellation = GraphCancellation(type(of: graph))
        guard let vertex = cancellation.checkedRead(currentVertex) else { return nil }
        return graph.indexedValue(predecessor(of: vertex, in: graph), or: nil)
    }

    /// Tree edge that leads to the current vertex, or nil at the start of the search.
    @inlinable public func predecessorEdge() -> Edge? {
        predecessorEdge(of: currentVertex)
    }

    // A custom visit can compute either endpoint on demand. Use one snapshot
    // of the root for both chain validation and the first projected vertex.
    @inlinable
    func projectRoute<Element>(
        in graph: some IncidenceGraph<Vertex, Edge>,
        includingRoot: (Vertex) -> Element? = { _ in nil },
        transform: (Vertex, Edge) -> Element
    ) -> [Element] {
        let cancellation = GraphCancellation(type(of: graph))
        guard let root = cancellation.checkedRead(source),
            let destination = cancellation.checkedRead(currentVertex)
        else { return [] }
        return graph.predecessorPath(
            from: root,
            to: destination,
            including: includingRoot(root),
            same: vertexEquality,
            predecessor: predecessorEdge(of:),
            transform: transform
        )
    }

    /// Vertices from the source through the current vertex.
    @inlinable public func vertices(in graph: some IncidenceGraph<Vertex, Edge>) -> [Vertex] {
        projectRoute(in: graph, includingRoot: Optional.some) { vertex, _ in vertex }
    }

    /// Edges on the route to the current vertex.
    @inlinable public func edges(in graph: some IncidenceGraph<Vertex, Edge>) -> [Edge] {
        projectRoute(in: graph) { _, edge in edge }
    }

    /// Route from the source to the current vertex, or nil if the visit has no valid route.
    /// The first visit of a search has a path with one vertex and no edges.
    @inlinable public func path(in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        GraphPath { projectRoute(in: graph, includingRoot: Optional.some, transform: $0) }
    }
}

extension BreadthFirstSearchVisits.Visit: SearchTreeVisit {}
extension DepthFirstSearchVisits.Visit: SearchTreeVisit {
    /// Whether DFS has discovered the vertex at this point in the search.
    @inlinable
    public func hasPath(to vertex: Vertex) -> Bool { depth(of: vertex) != nil }
}
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraVisits.Visit: SearchTreeVisit {}
    extension AStarVisits.Visit: SearchTreeVisit {}
#endif

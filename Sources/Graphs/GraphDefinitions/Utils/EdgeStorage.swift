import OrderedCollections

/// The changes made by inserting an edge into storage.
///
/// An insertion may also evict existing edges, such as a binary store replacing
/// its right child. Their previous endpoints let incidence caches remove them
/// after the underlying storage has already changed.
public struct EdgeInsertion<Vertex, Edge> {
    /// The inserted edge descriptor.
    public let edge: Edge
    /// Edges removed or replaced by the insertion, with their previous endpoints.
    public let removedEdges: [(edge: Edge, source: Vertex, destination: Vertex)]

    /// Creates an insertion result.
    @inlinable
    public init(edge: Edge, removedEdges: [(edge: Edge, source: Vertex, destination: Vertex)] = []) {
        self.edge = edge
        self.removedEdges = removedEdges
    }
}

extension EdgeInsertion: Sendable where Vertex: Sendable, Edge: Sendable {}

/// Stores edges between vertex descriptors and supplies both incidence directions.
public protocol EdgeStorage<Vertex> {
    associatedtype Vertex: Hashable
    associatedtype Edge: Hashable
    /// The sequence returned when enumerating all live edges.
    associatedtype Edges: Sequence<Edge>
    /// The sequence of edges leaving one vertex.
    associatedtype OutgoingEdges: Sequence<Edge> = Edges
    /// The sequence of edges entering one vertex.
    associatedtype IncomingEdges: Sequence<Edge> = Edges

    mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge
    /// Inserts an edge and reports any existing edges the insertion removes.
    ///
    /// The default implementation supports existing conformers by comparing live
    /// edges before and after insertion. Stores with known insertion behavior can
    /// report changes directly without scanning the graph.
    ///
    /// - Complexity: The default performs O(E) endpoint lookups and uses O(E) temporary storage.
    mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge>
    mutating func remove(edge: Edge)
    /// Removes an edge and returns its former endpoints, or `nil` if it was absent.
    ///
    /// Stores can override the default lookup-then-remove implementation to combine
    /// removal and endpoint retrieval in one storage operation.
    mutating func removeEdgeWithEndpoints(_ edge: Edge) -> (source: Vertex, destination: Vertex)?
    /// Removes several edges and skips any that are absent.
    ///
    /// The default removes one edge at a time. A store that moves the remaining edges
    /// on every removal can take out all of them in a single pass instead.
    mutating func remove(edges: OrderedSet<Edge>)
    /// Releases auxiliary storage for a vertex after all incident edges are removed.
    ///
    /// The default does nothing for stores without per-vertex cached state.
    mutating func removeIsolatedVertex(_ vertex: Vertex)
    func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)?
    func edges() -> Edges
    var edgeCount: Int { get }

    // Incidence operations
    func outgoingEdges(of vertex: Vertex) -> OutgoingEdges
    func outDegree(of vertex: Vertex) -> Int
    func incomingEdges(of vertex: Vertex) -> IncomingEdges
    func inDegree(of vertex: Vertex) -> Int
}

extension EdgeStorage {
    /// Looks up an edge's endpoints before removing it for existing conformers.
    @inlinable
    public mutating func removeEdgeWithEndpoints(_ edge: Edge) -> (source: Vertex, destination: Vertex)? {
        let previous = endpoints(of: edge)
        remove(edge: edge)
        return previous
    }

    /// Removes the edges one at a time.
    @inlinable
    public mutating func remove(edges: OrderedSet<Edge>) {
        for edge in edges { remove(edge: edge) }
    }

    /// Leaves storage unchanged when no per-vertex cleanup is needed.
    @inlinable
    public mutating func removeIsolatedVertex(_ vertex: Vertex) {}

    /// Inserts an edge and detects removed or replaced descriptors for existing conformers.
    @inlinable
    public mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
        let previous = edges().compactMap { edge -> (edge: Edge, source: Vertex, destination: Vertex)? in
            guard let endpoints = endpoints(of: edge) else { return nil }
            return (edge, endpoints.source, endpoints.destination)
        }
        let inserted = addEdge(from: source, to: destination)
        let removed = previous.filter { old in
            guard let current = endpoints(of: old.edge) else { return true }
            return old.edge == inserted || old.source != current.source || old.destination != current.destination
        }
        return EdgeInsertion(edge: inserted, removedEdges: removed)
    }
}

/// The position of a child in a binary graph.
public enum BinaryChildPosition: Sendable {
    /// The child visited before its parent in an inorder traversal.
    case left
    /// The child visited after its parent in an inorder traversal.
    case right
}

/// Edge storage with separate left and right child positions.
public protocol BinaryEdgeStorage: EdgeStorage {
    func leftEdge(of v: Vertex) -> Edge?
    func rightEdge(of v: Vertex) -> Edge?

    /// Installs a child in the requested position and reports any displaced edge.
    /// Returns `nil` without changes when the store cannot fill that position.
    mutating func setChild(of parent: Vertex, at position: BinaryChildPosition, to child: Vertex) -> EdgeInsertion<Vertex, Edge>?
}

extension BinaryEdgeStorage {
    /// Supports existing stores that fill the left position first. Override to support
    /// a right child with an empty left position, or a different insertion policy.
    @inlinable
    public mutating func setChild(of parent: Vertex, at position: BinaryChildPosition, to child: Vertex) -> EdgeInsertion<Vertex, Edge>? {
        if position == .right && leftEdge(of: parent) == nil { return nil }
        let previous = position == .left ? leftEdge(of: parent) : rightEdge(of: parent)
        guard let previous, let endpoints = removeEdgeWithEndpoints(previous) else {
            return addEdgeWithChanges(from: parent, to: child)
        }
        let insertion = addEdgeWithChanges(from: parent, to: child)
        return EdgeInsertion(edge: insertion.edge, removedEdges: [(previous, endpoints.source, endpoints.destination)] + insertion.removedEdges)
    }
}

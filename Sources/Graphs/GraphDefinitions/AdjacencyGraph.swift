import OrderedCollections

/// A protocol for graphs that provide direct access to adjacent vertices.
///
/// The representation determines which neighbors are returned. Adjacency lists
/// and matrices include predecessors and successors once each. Inline graphs
/// and directed graph families list the destinations of outgoing edges.
/// Use `successors(of:)` or `predecessors(of:)` when direction or multiplicity matters.
/// Use `weakNeighbors(of:)` or `weakNeighborIndex()` for distinct neighbors in either direction.
public protocol AdjacencyGraph: Graph {
    associatedtype AdjacentVertices: Sequence<VertexDescriptor>

    /// Returns the representation's sequence of adjacent vertices.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A sequence of adjacent vertex descriptors
    func adjacentVertices(of vertex: VertexDescriptor) -> AdjacentVertices
}

extension AdjacencyGraph where Self: BidirectionalGraph, VertexDescriptor: Hashable {
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> OrderedSet<VertexDescriptor> {
        weakNeighbors(of: vertex)
    }
}

extension BidirectionalGraph where VertexDescriptor: Hashable {
    /// Returns distinct neighbors in either direction, including the vertex itself for a loop.
    /// Successors come first in outgoing order, then previously unseen predecessors in incoming order.
    /// Use the incidence sequences directly to distinguish parallel edges.
    @inlinable
    public func weakNeighbors(of vertex: VertexDescriptor) -> OrderedSet<VertexDescriptor> {
        var neighbors = OrderedSet(successors(of: vertex))
        guard !hasRunOut else { return [] }
        neighbors.formUnion(predecessors(of: vertex))
        return hasRunOut ? [] : neighbors
    }
}

import OrderedCollections

/// A protocol for graphs that provide direct access to adjacent vertices.
///
/// Adjacency follows the direction of the edges. The adjacent vertices are the destinations
/// of the outgoing edges, so a single road from A to B lists B for A and nothing for B.
/// An edge of an undirected graph leaves both of its endpoints, and each lists the other.
///
/// Use `predecessors(of:)` for the sources of incoming edges, and `weakNeighbors(of:)` or
/// `weakNeighborIndex()` for distinct neighbors in either direction.
public protocol AdjacencyGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The sequence of neighbors of one vertex.
    associatedtype AdjacentVertices: Sequence<VertexDescriptor>

    /// Returns the destination of each outgoing edge, in the order of `outgoingEdges(of:)`.
    ///
    /// Parallel edges list their destination once each, and a loop lists the vertex itself.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A sequence of adjacent vertex descriptors
    func adjacentVertices(of vertex: VertexDescriptor) -> AdjacentVertices
}

extension AdjacencyGraph where Self: IncidenceGraph, AdjacentVertices == [VertexDescriptor] {
    /// Returns the destination of each outgoing edge, in the order of `outgoingEdges(of:)`.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> [VertexDescriptor] {
        let neighbors = Array(successors(of: vertex))
        return hasRunOut ? [] : neighbors
    }
}

extension BidirectionalGraph where VertexDescriptor: Hashable {
    /// Returns distinct neighbors in either direction, including the vertex itself for a loop.
    /// Successors come first in outgoing order, then previously unseen predecessors in incoming order.
    /// Use the incidence sequences directly to distinguish parallel edges.
    @inlinable
    public func weakNeighbors(of vertex: VertexDescriptor) -> UniqueElements<VertexDescriptor> {
        if Self.self is any UndirectedIncidenceGraph.Type {
            var distinct: OrderedSet<VertexDescriptor> = []
            if visitPairedNeighbors(of: vertex, { distinct.append($0) }) {
                return hasRunOut ? [] : UniqueElements(distinct)
            }
        }
        var neighbors = OrderedSet(successors(of: vertex))
        guard !hasRunOut else { return [] }
        neighbors.formUnion(predecessors(of: vertex))
        return hasRunOut ? [] : UniqueElements(neighbors)
    }
}

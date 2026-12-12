import OrderedCollections

/// A protocol for graphs that provide direct access to adjacent vertices.
///
/// The representation determines which neighbors are returned. Adjacency lists
/// and matrices include predecessors and successors once each. Inline graphs
/// and directed graph families list the destinations of outgoing edges.
/// Use `successors(of:)` or `predecessors(of:)` when direction matters.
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
        var result: OrderedSet<VertexDescriptor> = []
        result.append(contentsOf: outgoingEdges(of: vertex).compactMap(destination))
        result.append(contentsOf: incomingEdges(of: vertex).compactMap(source))
        return result
    }
}

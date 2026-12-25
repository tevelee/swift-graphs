/// A protocol for edge representations.
///
/// EdgeProtocol defines the interface for edges in a graph, providing access to
/// source and destination vertices. This protocol is used by various graph implementations
/// including lazy graphs (where edges are computed on demand) and inline graphs
/// (where edges are stored explicitly).
public protocol EdgeProtocol<Vertex> {
    /// The type of both endpoints.
    associatedtype Vertex

    /// The vertex that the edge leaves.
    var source: Vertex { get }
    /// The vertex that the edge enters.
    var destination: Vertex { get }
}

/// A simple edge implementation.
///
/// SimpleEdge provides a basic implementation of EdgeProtocol that stores
/// source and destination vertices directly.
public struct SimpleEdge<Vertex>: EdgeProtocol {
    /// The vertex that the edge leaves.
    public let source: Vertex
    /// The vertex that the edge enters.
    public let destination: Vertex

    /// Creates an edge between two vertices.
    @inlinable
    public init(source: Vertex, destination: Vertex) {
        self.source = source
        self.destination = destination
    }
}

extension SimpleEdge: Equatable where Vertex: Equatable {}
extension SimpleEdge: Hashable where Vertex: Hashable {}
extension SimpleEdge: Sendable where Vertex: Sendable {}
extension SimpleEdge: Encodable where Vertex: Encodable {}
extension SimpleEdge: Decodable where Vertex: Decodable {}

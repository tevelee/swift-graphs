/// A protocol for graphs that support adding and removing vertices.
///
/// Vertex-mutable graphs allow dynamic modification of the vertex set,
/// enabling the construction and modification of graphs at runtime.
public protocol VertexMutableGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// Adds a new vertex to the graph.
    ///
    /// - Returns: The descriptor of the newly added vertex
    @discardableResult
    mutating func addVertex() -> VertexDescriptor

    #if swift(>=6.2)
        /// Removes a vertex and its incident edges.
        mutating func remove(vertex: consuming VertexDescriptor)
    #else
        /// Removes a vertex and its incident edges.
        mutating func remove(vertex: VertexDescriptor)
    #endif
}

/// A protocol for graphs that support adding and removing edges.
///
/// Edge-mutable graphs allow dynamic modification of the edge set,
/// enabling the construction and modification of graph connectivity at runtime.
public protocol EdgeMutableGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// Adds a new edge to the graph.
    ///
    /// - Parameters:
    ///   - source: The source vertex of the edge
    ///   - destination: The destination vertex of the edge
    /// - Returns: The descriptor of the newly added edge, or `nil` if the edge could not be added
    @discardableResult
    mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor?

    #if swift(>=6.2)
        /// Removes an edge. Its endpoints stay in the graph.
        mutating func remove(edge: consuming EdgeDescriptor)
    #else
        /// Removes an edge. Its endpoints stay in the graph.
        mutating func remove(edge: EdgeDescriptor)
    #endif
}

/// A protocol for graphs that support both vertex and edge modification.
///
/// Mutable graphs allow complete dynamic modification of both the vertex and edge sets,
/// providing full flexibility for graph construction and modification.
public protocol MutableGraph<VertexDescriptor, EdgeDescriptor>: VertexMutableGraph, EdgeMutableGraph {}

/// A protocol that defines the basic structure of a graph.
///
/// This is the fundamental protocol that all graph types must conform to. It defines the basic
/// vertex and edge descriptor types that a graph uses, but doesn't specify any operations.
/// Specific graph capabilities are defined by additional protocols that extend this base.
///
/// - Note: This protocol is intentionally minimal to allow for maximum flexibility in graph
///   implementations. Concrete graph types should conform to additional protocols like
///   `IncidenceGraph`, `VertexListGraph`, etc. to provide specific functionality.
public protocol Graph<VertexDescriptor, EdgeDescriptor> {
    /// The type used to identify vertices in this graph.
    associatedtype VertexDescriptor

    /// The type used to identify edges in this graph.
    associatedtype EdgeDescriptor
}

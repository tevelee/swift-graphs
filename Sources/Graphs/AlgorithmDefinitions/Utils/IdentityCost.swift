/// A graph that reads a single stored value by edge descriptor.
public protocol EdgeValuedGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The stored value type.
    associatedtype Payload

    /// Reads the stored value of a live edge.
    ///
    /// In generic code that also requires ``EdgePropertyGraph``, an untyped
    /// `graph[edge]` prefers the named properties. Use `graph.costs(.value)[edge]`
    /// to select the stored value even if both results have the same type.
    @_disfavoredOverload
    subscript(edge: EdgeDescriptor) -> Payload { get }
}
extension KeyedGraph: EdgeValuedGraph {
    public typealias Payload = EdgeValue
}
extension CostDefinition where Graph: EdgeValuedGraph, Cost == Graph.Payload {
    /// Reads the whole stored value of an `EdgeValuedGraph`. For a field on the edge descriptor, use `.edge(\.minutes)`.
    ///
    /// For a field on a stored record, use `.value(\.minutes)`.
    /// A strategy called without `weight:` or `capacity:` reads this value, so `.bellmanFord()` is `.bellmanFord(weight: .value)`.
    /// For signed values known to be nonnegative, pass `.nonnegative(.value)` explicitly.
    public static var value: Self { .init { edge, graph in graph[edge] } }
}

extension CostDefinition where Graph: EdgeValuedGraph {
    /// Converts the stored edge value to a cost. Use `.value(\.minutes)` for a record or `.value { fares[$0, default: 8] }` for a label.
    ///
    /// The closure receives the stored value, including through graph views. Use ``edge(_:)`` to read the edge descriptor.
    @inlinable
    public static func value(_ extract: @escaping (Graph.Payload) -> Cost) -> Self {
        .init { edge, graph in extract(graph[edge]) }
    }
}

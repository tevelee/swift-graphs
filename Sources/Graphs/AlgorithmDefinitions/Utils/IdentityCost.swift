/// A graph that reads a single stored value by edge descriptor.
public protocol EdgeValuedGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The stored value type.
    associatedtype Payload
    /// Reads a value for a live edge in this graph.
    subscript(edge: EdgeDescriptor) -> Payload { get }
}
extension KeyedGraph: EdgeValuedGraph {
    public typealias Payload = EdgeValue
}
extension CostDefinition where Graph: EdgeValuedGraph, Cost == Graph.Payload {
    /// Uses the entire stored value, for example `.dijkstra(weight: .value)` for unsigned distances.
    ///
    /// A strategy called without `weight:` or `capacity:` reads this value, so `.bellmanFord()` is `.bellmanFord(weight: .value)`.
    /// For signed values known to be nonnegative, pass `.nonnegative(.value)` explicitly.
    public static var value: Self { .init { edge, graph in graph[edge] } }
}

extension CostDefinition where Graph: EdgeValuedGraph {
    /// Reads a field of the stored edge value, including through graph views.
    @inlinable
    public static func value(_ extract: @escaping (Graph.Payload) -> Cost) -> Self {
        .init { edge, graph in extract(graph[edge]) }
    }

    /// Reads a signed field known to be nonnegative. Only values read by the algorithm are checked.
    @inlinable
    public static func nonnegativeValue<Value>(_ extract: @escaping (Graph.Payload) -> Value) -> Self where Cost == Nonnegative<Value> {
        .nonnegative(.value(extract))
    }
}

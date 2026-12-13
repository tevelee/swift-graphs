/// A graph that reads a single stored value by edge descriptor.
public protocol EdgeValuedGraph: Graph {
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
    public static var value: Self { .init { edge, graph in graph[edge] } }
}

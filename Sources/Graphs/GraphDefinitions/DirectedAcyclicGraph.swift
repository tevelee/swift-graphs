/// A directed graph with no directed cycles.
///
/// Acyclicity alone requires neither a vertex list nor a stored order. Use
/// ``TopologicallyOrderedGraph`` for algorithms that need a complete order.
public protocol DirectedAcyclicGraph<VertexDescriptor, EdgeDescriptor>: IncidenceGraph {}

/// A finite directed graph that supplies a complete topological order.
///
/// The order contains each listed vertex exactly once, including isolates. Every edge
/// points from an earlier vertex to a later one. The order can differ from `vertices()`.
/// Keep the topology and any view predicates stable while consuming the order.
public protocol TopologicallyOrderedGraph<VertexDescriptor, EdgeDescriptor>: DirectedAcyclicGraph, VertexListGraph {
    /// A reusable sequence that supports both forward and backward passes.
    associatedtype TopologicalOrder: BidirectionalCollection<VertexDescriptor>

    /// A valid order available without performing another topological sort.
    var topologicalOrder: TopologicalOrder { get }
}

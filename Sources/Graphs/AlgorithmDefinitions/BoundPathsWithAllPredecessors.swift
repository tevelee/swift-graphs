/// Saved tied routes paired with the original graph. Binding retains the graph
/// without copying its rows or running another search. Keep the graph and costs
/// unchanged while using the result, including during lazy enumeration.
public struct BoundPathsWithAllPredecessors<Base: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>
where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base
    @usableFromInline let saved: ShortestPathsWithAllPredecessors<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>

    @inlinable
    init(graph: Base, saved: ShortestPathsWithAllPredecessors<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>) {
        self.graph = graph
        self.saved = saved
    }

    /// The starting vertex shared by all routes.
    @inlinable public var source: Base.VertexDescriptor { saved.source }

    /// Whether the search finished and retained its labels and predecessors.
    @inlinable public var isComplete: Bool { saved.isComplete }

    /// Reads the saved cost. Missing labels and interrupted lookups return nil.
    @inlinable
    public func distance(to vertex: Base.VertexDescriptor) -> Cost<Weight>? {
        graph.indexedValue(saved.distance(to: vertex), or: nil)
    }

    /// Whether a finite cost was saved. An interrupted lookup returns false.
    @inlinable
    public func hasPath(to vertex: Base.VertexDescriptor) -> Bool {
        distance(to: vertex)?.finiteValue != nil
    }

    /// Follows the first optimal predecessor at each step.
    @inlinable
    public func path(to vertex: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        saved.path(to: vertex, in: graph)
    }

    /// Reconstructs one vertex-simple route at a time. Parallel edges remain distinct.
    @inlinable
    public func paths(to vertex: Base.VertexDescriptor) -> AnySequence<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>> {
        saved.paths(to: vertex, in: graph)
    }

    /// Collects every tied route. Use `paths(to:)` to read a prefix instead.
    @inlinable
    public func allPaths(to vertex: Base.VertexDescriptor) -> [GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>] {
        saved.allPaths(to: vertex, in: graph)
    }

    /// Counts tied routes under the original cost rule. Returns zero for an unreachable vertex
    /// and nil for a missing label, invalid predecessor, interruption or fixed-width overflow.
    /// - Complexity: Expected O(V + E) over acyclic predecessors. Zero-cost cycles can take exponential time.
    @inlinable
    public func pathCount<Count: Numeric>(to vertex: Base.VertexDescriptor, as type: Count.Type = Int.self) -> Count? {
        saved.pathCount(to: vertex, in: graph, as: type)
    }
}

extension BoundPathsWithAllPredecessors: Sendable
where Base: Sendable, Base.VertexDescriptor: Sendable, Base.EdgeDescriptor: Sendable, Weight: Sendable {}

extension ShortestPathsWithAllPredecessors {
    /// Pairs these routes with the original, unchanged graph for repeated lookups.
    /// Binding does not validate the saved edges or snapshot a reference-backed graph.
    /// - Complexity: O(1). No vertices or edges are read.
    @inlinable
    public func bound<G: IncidenceGraph<Vertex, Edge>>(to graph: G) -> BoundPathsWithAllPredecessors<G, Weight> {
        .init(graph: graph, saved: self)
    }
}

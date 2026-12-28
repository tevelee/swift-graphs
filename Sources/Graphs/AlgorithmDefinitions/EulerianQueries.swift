/// Queries for trails that use each edge exactly once.
///
/// Use `hasPath()` or `hasCycle()` for a decision. With the Advanced trait,
/// `path()` and `cycle()` construct the trail. Each call reads the graph
/// independently. On a single-pass graph, ask for the trail directly if you need it.
public struct EulerianQueries<Base: BidirectionalGraph & VertexListGraph> where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base

    @inlinable
    init(_ graph: Base) { self.graph = graph }
}

extension EulerianQueries: Sendable where Base: Sendable {}

extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Tests or constructs trails that use every edge exactly once.
    /// Accessing this property reads no vertices or edges.
    @inlinable
    public var eulerian: EulerianQueries<Self> { .init(self) }
}

/// Sums edge values between vertices of a rooted forest, ignoring edge direction.
///
/// Build with `pathSumIndex(using:)`. Each link contributes its parent-to-child
/// value in either direction. Rebuild after changing the topology or values.
public struct PathSumIndex<Vertex: Hashable, Value: AdditiveArithmetic> {
    /// The same ancestor tables can answer hop and position queries.
    public let ancestors: AncestorIndex<Vertex>
    @usableFromInline let totals: [Value]

    @inlinable
    init(ancestors: AncestorIndex<Vertex>, totals: [Value]) {
        self.ancestors = ancestors
        self.totals = totals
    }

    /// Sums the two branches below their lowest common ancestor.
    ///
    /// Returns zero at a single vertex and nil for absent or disconnected vertices.
    /// Each branch sum and the final total must be representable. Subtracting
    /// nearly equal floating-point totals can lose precision.
    /// - Complexity: Expected O(log(h + 2)) time for height h and constant-time arithmetic.
    @inlinable
    public func sum(from first: Vertex, to second: Vertex) -> Value? {
        guard let (a, common, b) = ancestors.pathRanks(from: first, to: second) else { return nil }
        if a == b { return .zero }
        let prefix = totals[common]
        return (totals[a] - prefix) + (totals[b] - prefix)
    }
}

extension PathSumIndex: Sendable where Vertex: Sendable, Value: Sendable {}

extension RootedForest where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Prepares repeated path sums with one property read per edge.
    ///
    /// The ancestor tables and root-to-vertex totals share one scan of the forest.
    /// Indexed rooted trees and forests supply the parent links directly. Only
    /// the property map needs to look up edge values in the base graph.
    /// All root-to-vertex totals must be representable in the value type.
    /// - Complexity: Expected O(V log(h + 2)) time and space for height h,
    ///   linear enumeration and constant-time arithmetic and map reads.
    @inlinable
    public func pathSumIndex<Value: AdditiveArithmetic>(
        using values: some PropertyMap<EdgeDescriptor, Value>
    ) -> PathSumIndex<VertexDescriptor, Value> {
        let (ancestors, totals) = AncestorIndex.build(self, initial: Value.zero) { $0 + values[$1] }
        return PathSumIndex(ancestors: ancestors, totals: totals)
    }
}

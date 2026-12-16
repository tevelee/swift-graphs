/// Sums edge values between vertices of a rooted forest, ignoring edge direction.
///
/// Build with `pathSumIndex(using:)`. Each link contributes its parent-to-child
/// value in either direction. Rebuild after changing the topology or values.
public struct PathSumIndex<Vertex: Hashable, Value: AdditiveArithmetic> {
    /// The same ancestor tables can answer hop and position queries.
    public let ancestors: AncestorIndex<Vertex>
    fileprivate let totals: [Vertex: Value]

    /// Sums the two branches below their lowest common ancestor.
    ///
    /// Returns zero at a single vertex and nil for absent or disconnected vertices.
    /// Each branch sum and the final total must be representable. Subtracting
    /// nearly equal floating-point totals can lose precision.
    /// - Complexity: Expected O(log(h + 2)) time for height h and constant-time arithmetic.
    public func sum(from first: Vertex, to second: Vertex) -> Value? {
        guard let common = ancestors.lowestCommonAncestor(of: first, and: second),
            let prefix = totals[common], let a = totals[first], let b = totals[second]
        else { return nil }
        return (a - prefix) + (b - prefix)
    }
}

extension PathSumIndex: Sendable where Vertex: Sendable, Value: Sendable {}

extension RootedForest where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Prepares repeated path sums with one property read per edge.
    ///
    /// Builds the ancestor tables and computes root-to-vertex totals in separate
    /// passes. All root-to-vertex totals must be representable in the value type.
    /// - Complexity: Expected O(V log(h + 2)) time and space for height h,
    ///   linear enumeration and constant-time arithmetic and map reads.
    public func pathSumIndex<Value: AdditiveArithmetic>(
        using values: some PropertyMap<EdgeDescriptor, Value>
    ) -> PathSumIndex<VertexDescriptor, Value> {
        PathSumIndex(ancestors: ancestorIndex(), totals: pathValues(initial: .zero) { $0 + values[$1] })
    }
}

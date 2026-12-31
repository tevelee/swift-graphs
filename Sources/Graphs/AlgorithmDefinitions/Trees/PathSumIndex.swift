/// Sums edge values between vertices of a rooted forest, ignoring edge direction.
///
/// Build with `pathSumIndex(using:)`. Each link contributes its parent-to-child
/// value in either direction. Rebuild after changing the topology or values.
public struct PathSumIndex<Vertex: Hashable, Value: AdditiveArithmetic> {
    /// The same ancestor tables can answer hop and position queries.
    public let ancestors: AncestorIndex<Vertex>
    @usableFromInline let totals: [Value]
    @usableFromInline let wraps: [Int]?

    @inlinable
    init(ancestors: AncestorIndex<Vertex>, totals: [Value], wraps: [Int]?) {
        self.ancestors = ancestors
        self.totals = totals
        self.wraps = wraps
    }

    /// Sums the two branches below their lowest common ancestor.
    ///
    /// Returns zero at a single vertex and nil for absent or disconnected vertices.
    /// With fixed-width integers, only the final sum needs to fit. A sum
    /// outside the type's range returns nil.
    /// Other values use ordinary addition and subtraction. Subtracting nearly
    /// equal floating-point totals can lose precision.
    /// - Complexity: Expected O(log(h + 2)) time for height h and constant-time arithmetic.
    @inlinable
    public func sum(from first: Vertex, to second: Vertex) -> Value? {
        guard let (a, common, b) = ancestors.pathRanks(from: first, to: second) else { return nil }
        if a == b { return .zero }
        func total(_ rank: Int) -> RelaxationDistance<Value> {
            RelaxationDistance(totals[rank], wraps: wraps?[rank] ?? 0)
        }
        let prefix = total(common)
        let sum = (total(a) - prefix) + (total(b) - prefix)
        return sum.cost.finiteValue
    }
}

extension PathSumIndex: Sendable where Vertex: Sendable, Value: Sendable {}

extension RootedForest where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Prepares repeated path sums with one property read per edge.
    ///
    /// The ancestor tables and root-to-vertex totals share one scan of the forest.
    /// Indexed rooted trees and forests supply the parent links directly. Only
    /// the property map needs to look up edge values in the base graph.
    /// Fixed-width integer totals can exceed the range of the edge values.
    /// If one does, the index allocates one extra `Int` per vertex.
    /// - Complexity: Expected O(V log(h + 2)) time and space for height h,
    ///   linear enumeration and constant-time arithmetic and map reads.
    @inlinable
    public func pathSumIndex<Value: AdditiveArithmetic>(
        using values: some PropertyMap<EdgeDescriptor, Value>
    ) -> PathSumIndex<VertexDescriptor, Value> {
        // Keep the usual one value per vertex until a prefix actually overflows.
        var wraps: [Int]?
        let (ancestors, totals) = AncestorIndex.build(self, initial: Value.zero) { value, edge, link in
            let parent = RelaxationDistance(value, wraps: wraps?[link.parent] ?? 0)
            let child = parent + RelaxationDistance(values[edge])
            if child.wraps != 0 {
                if wraps == nil { wraps = Array(repeating: 0, count: link.count) }
                wraps?[link.child] = child.wraps
            }
            return child.value
        }
        return PathSumIndex(ancestors: ancestors, totals: totals, wraps: totals.isEmpty ? nil : wraps)
    }
}

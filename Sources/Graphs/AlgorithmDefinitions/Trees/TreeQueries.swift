// All contributions are nonnegative. Check the remaining capacity before
// adding so we can keep supporting arbitrary-precision BinaryInteger types.
@inlinable
func addingHops<Count: BinaryInteger>(_ lhs: Count, _ rhs: Count, maximum: Count?) throws -> Count {
    if let maximum, lhs > maximum - rhs { throw VerificationError.overflow }
    return lhs + rhs
}

extension IndexedRootedTree {
    /// Returns the deepest vertex on both root paths, or nil if either vertex
    /// lies outside this tree. A vertex counts as its own common ancestor.
    ///
    /// Walks the parent path from the first vertex until the second lies in
    /// its subtree. For many queries on a deep tree, prepare an `ancestorIndex()`.
    /// - Complexity: O(h + 1) time for height h, O(1) additional space.
    @inlinable
    public func lowestCommonAncestor(of first: VertexDescriptor, and second: VertexDescriptor) -> VertexDescriptor? {
        guard var i = preorderIndex(of: first), let j = preorderIndex(of: second) else { return nil }
        let cancellation = GraphCancellation(Self.self)
        while j < i || j >= storage.nodes[i].end {
            guard !cancellation.hasRunOut else { return nil }
            i = storage.nodes[i].parent
        }
        return storage.order[i]
    }

    /// Sums the distances from each vertex to all vertices of this tree.
    ///
    /// Distances count edges in either direction, ignoring weights. Moving
    /// from a parent into a subtree of size k makes k vertices one hop closer
    /// and the other V - k vertices one hop farther away. A single preorder
    /// pass therefore suffices after computing the sum at the root.
    ///
    /// Returns an empty dictionary if any sum exceeds the fixed-width count type.
    /// Pass `as: Int64.self` for large trees on a platform with 32-bit integers.
    /// - Complexity: O(V) expected time and space for fixed-width counts.
    @inlinable
    public func distanceSums<Count: BinaryInteger>(as type: Count.Type = Int.self) -> [VertexDescriptor: Count] {
        let cancellation = GraphCancellation(Self.self)
        let nodes = storage.nodes
        let maximum = (type as? any FixedWidthInteger.Type)?.max as? Count
        var rootSum: Count = 0
        for i in bounds {
            guard !cancellation.hasRunOut, let depth = Count(exactly: nodes[i].depth - nodes[bounds.lowerBound].depth),
                let total = try? addingHops(rootSum, depth, maximum: maximum)
            else { return [:] }
            rootSum = total
        }
        let count = bounds.count
        var result = [root: rootSum]
        for i in bounds.dropFirst() {
            guard !cancellation.hasRunOut else { return [:] }
            let size = nodes[i].end - i
            let parent = storage.order[nodes[i].parent]
            guard let parentSum = result[parent], !cancellation.hasRunOut else { return [:] }
            // The root sum covers at least one hop per non-root vertex, so
            // both branch sizes fit. Each subtree vertex contributed at least
            // one hop to the parent sum. Subtract those hops before adding.
            guard let total = try? addingHops(parentSum - Count(size), Count(count - size), maximum: maximum) else { return [:] }
            result[storage.order[i]] = total
        }
        return cancellation.hasRunOut ? [:] : result
    }
}

extension RootedForest where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Computes a value for every subtree in a single bottom-up pass.
    ///
    /// Starts each vertex with its own value. For each child in outgoing edge
    /// order, passes the running value, its child edge and the child's completed
    /// value to `combining`. A leaf keeps its initial value.
    ///
    /// ```swift
    /// let sizes = tree.subtreeValues(initial: { _ in 1 }, combining: { total, _, size in
    ///     total += size
    /// })
    /// ```
    ///
    /// - Complexity: O(V) expected time and space assuming constant-time
    ///   callbacks and linear iteration over the forest.
    @inlinable
    public func subtreeValues<Value>(
        initial: (VertexDescriptor) throws -> Value,
        combining combine: (inout Value, EdgeDescriptor, Value) throws -> Void
    ) rethrows -> [VertexDescriptor: Value] {
        let cancellation = GraphCancellation(Self.self)
        var values: [VertexDescriptor: Value] = [:]
        guard !cancellation.hasRunOut else { return [:] }
        for vertex in cancellation.elements(topologicalOrder.reversed()) {
            var value = try initial(vertex)
            guard !cancellation.hasRunOut else { return [:] }
            for edge in cancellation.elements(outgoingEdges(of: vertex)) {
                guard let child = destination(of: edge), !cancellation.hasRunOut, let contribution = values[child] else { continue }
                guard !cancellation.hasRunOut else { return [:] }
                try combine(&value, edge, contribution)
            }
            guard !cancellation.hasRunOut else { return [:] }
            values.updateValue(value, forKey: vertex)
        }
        return cancellation.hasRunOut ? [:] : values
    }

    /// Returns the maximum number of edges from each vertex down to a leaf.
    /// Leaves have height zero. No incoming edges are required.
    /// - Complexity: O(V) expected time and space.
    @inlinable
    public func heights() -> [VertexDescriptor: Int] {
        subtreeValues(
            initial: { _ in 0 },
            combining: { height, _, child in
                height = max(height, child + 1)
            }
        )
    }
}

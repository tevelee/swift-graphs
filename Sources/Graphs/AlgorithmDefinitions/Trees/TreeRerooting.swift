extension Tree where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Computes a whole-tree aggregate for each possible root, treating links as undirected.
    ///
    /// Each vertex starts with its own value. Combine the contribution from its
    /// original parent first (if present), then its children in outgoing order.
    /// The operation must be associative. It need not be commutative.
    ///
    /// `across` transforms a completed branch as it crosses the connecting edge.
    /// It runs once in each direction with the original edge descriptor both times.
    /// For example, find the greatest number of hops from each vertex to any other.
    ///
    /// ```swift
    /// let farthest = tree.rerootedValues(initial: { _ in 0 }, combining: max, across: { hops, _ in hops + 1 })
    /// ```
    ///
    /// - Complexity: O(V) expected time and space for constant-time operations
    ///   on fixed-size values and linear iteration over the tree.
    public func rerootedValues<Value>(
        initial: (VertexDescriptor) throws -> Value,
        combining combine: (Value, Value) throws -> Value,
        across transfer: (Value, EdgeDescriptor) throws -> Value
    ) rethrows -> [VertexDescriptor: Value] {
        let cancellation = GraphCancellation(Self.self)
        var values: [VertexDescriptor: Value] = [:]
        var branches: [VertexDescriptor: Value] = [:]

        // First send each child's completed subtree toward its parent.
        for vertex in topologicalOrder.reversed() {
            guard !cancellation.hasRunOut else { return [:] }
            var total = try initial(vertex)
            values.updateValue(total, forKey: vertex)
            for edge in outgoingEdges(of: vertex) {
                guard !cancellation.hasRunOut, let child = destination(of: edge), let subtree = branches[child] else { return [:] }
                let contribution = try transfer(subtree, edge)
                branches.updateValue(contribution, forKey: child)
                total = try combine(total, contribution)
            }
            branches.updateValue(total, forKey: vertex)
        }

        // A parent replaces each child's upward contribution with the answer
        // from the other side. Save prefixes so excluding a child needs no inverse.
        var row: [(child: VertexDescriptor, edge: EdgeDescriptor, before: Value)] = []
        for vertex in topologicalOrder {
            guard !cancellation.hasRunOut, var total = values[vertex] else { return [:] }
            if vertex != root { total = try combine(total, branches[vertex]!) }
            row.removeAll(keepingCapacity: true)
            for edge in outgoingEdges(of: vertex) {
                guard !cancellation.hasRunOut, let child = destination(of: edge) else { return [:] }
                row.append((child, edge, total))
                total = try combine(total, branches[child]!)
            }
            values.updateValue(total, forKey: vertex)

            var suffix: Value?
            for (child, edge, before) in row.reversed() {
                guard !cancellation.hasRunOut else { return [:] }
                let outside = try suffix.map { try combine(before, $0) } ?? before
                let contribution = branches[child]!
                branches.updateValue(try transfer(outside, edge), forKey: child)
                suffix = try suffix.map { try combine(contribution, $0) } ?? contribution
            }
        }
        return cancellation.hasRunOut ? [:] : values
    }

    /// Measures the greatest distance in hops from each vertex, following tree edges either way.
    ///
    /// The radius and diameter are both zero for a singleton. On a subtree only
    /// vertices in that branch participate. Use `eccentricities(using:)` with
    /// the Analysis trait to follow the directed edges instead.
    /// - Complexity: O(V) expected time and space.
    public func undirectedEccentricities() -> Eccentricities<VertexDescriptor, Int> {
        let hops = rerootedValues(initial: { _ in 0 }, combining: max, across: { hops, _ in hops + 1 })
        return Eccentricities(values: hops.mapValues(Cost.finite))
    }
}

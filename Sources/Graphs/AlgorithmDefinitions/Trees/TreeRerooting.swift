extension RootedForest where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Computes an aggregate for each possible root within its own component.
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
    ///   on fixed-size values and linear iteration over the forest.
    @inlinable
    public func rerootedValues<Value>(
        initial: (VertexDescriptor) throws -> Value,
        combining combine: (Value, Value) throws -> Value,
        across transfer: (Value, EdgeDescriptor) throws -> Value
    ) rethrows -> [VertexDescriptor: Value] {
        let cancellation = GraphCancellation(Self.self)
        var values: [VertexDescriptor: Value] = [:]
        var branches: [VertexDescriptor: Value] = [:]

        // Capture each outgoing sequence once. A second traversal may be empty
        // or visit siblings in a different order.
        var rows: [(vertex: VertexDescriptor, range: Range<Int>)] = []
        var children: [(child: VertexDescriptor, edge: EdgeDescriptor, contribution: Value)] = []
        guard !cancellation.hasRunOut else { return [:] }
        for vertex in cancellation.elements(topologicalOrder.reversed()) {
            var total = try initial(vertex)
            guard !cancellation.hasRunOut else { return [:] }
            values.updateValue(total, forKey: vertex)
            let start = children.count
            guard !cancellation.hasRunOut else { return [:] }
            for edge in cancellation.elements(outgoingEdges(of: vertex)) {
                guard let child = destination(of: edge), !cancellation.hasRunOut,
                    let subtree = branches.removeValue(forKey: child), !cancellation.hasRunOut
                else { return [:] }
                let contribution = try transfer(subtree, edge)
                guard !cancellation.hasRunOut else { return [:] }
                children.append((child, edge, contribution))
                total = try combine(total, contribution)
            }
            if start < children.count {
                rows.append((vertex, start ..< children.count))
            }
            guard !cancellation.hasRunOut else { return [:] }
            branches.updateValue(total, forKey: vertex)
        }

        // Parents precede children on the return pass. Leaves already have
        // their final value once their parent's contribution arrives.
        var prefixes: [Value] = []
        for (vertex, range) in rows.reversed() {
            guard !cancellation.hasRunOut, var total = values[vertex] else { return [:] }
            prefixes.removeAll(keepingCapacity: true)
            for branch in children[range] {
                guard !cancellation.hasRunOut else { return [:] }
                prefixes.append(total)
                total = try combine(total, branch.contribution)
            }
            guard !cancellation.hasRunOut else { return [:] }
            values.updateValue(total, forKey: vertex)

            var suffix: Value?
            for (child, edge, contribution) in children[range].reversed() {
                guard !cancellation.hasRunOut else { return [:] }
                let before = prefixes.removeLast()
                let outside = try suffix.map { try combine(before, $0) } ?? before
                guard !cancellation.hasRunOut, let seed = values[child], !cancellation.hasRunOut else { return [:] }
                let incoming = try transfer(outside, edge)
                guard !cancellation.hasRunOut else { return [:] }
                let updated = try combine(seed, incoming)
                guard !cancellation.hasRunOut else { return [:] }
                values.updateValue(updated, forKey: child)
                guard !cancellation.hasRunOut else { return [:] }
                suffix = try suffix.map { try combine(contribution, $0) } ?? contribution
            }
        }
        return cancellation.hasRunOut ? [:] : values
    }

    /// Sums hop distances to the other vertices of each vertex's own tree.
    ///
    /// Links count in both directions. An isolate has sum zero. If any sum
    /// exceeds the fixed-width count type, the entire result is empty.
    /// - Complexity: O(V) expected time and space for fixed-width counts.
    @inlinable
    public func distanceSums<Count: BinaryInteger>(as type: Count.Type = Int.self) -> [VertexDescriptor: Count] {
        typealias Summary = (size: Int, sum: Count)
        let maximum = (type as? any FixedWidthInteger.Type)?.max as? Count
        let totals: [VertexDescriptor: Summary]? = try? rerootedValues(
            initial: { _ in (1, .zero) },
            combining: { lhs, rhs in
                (lhs.size + rhs.size, try addingHops(lhs.sum, rhs.sum, maximum: maximum))
            },
            across: { branch, _ in
                guard let size = Count(exactly: branch.size) else { throw VerificationError.overflow }
                return (branch.size, try addingHops(branch.sum, size, maximum: maximum))
            }
        )
        return totals?.mapValues { $0.sum } ?? [:]
    }
}

extension RootedTree where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Measures the greatest distance in hops from each vertex, following tree edges either way.
    ///
    /// The radius and diameter are both zero for a singleton. On a subtree only
    /// vertices in that branch participate. Use `eccentricities(using:)` with
    /// the Analysis trait to follow the directed edges instead.
    /// - Complexity: O(V) expected time and space.
    @inlinable
    public func undirectedEccentricities() -> Eccentricities<VertexDescriptor, Int> {
        let hops = rerootedValues(initial: { _ in 0 }, combining: max, across: { hops, _ in hops + 1 })
        // A tree always contains at least one vertex.
        return Eccentricities(values: hops.mapValues(Cost.finite), isComplete: !hops.isEmpty)
    }
}

extension IndexedTree {
    /// Computes the aggregate around each vertex without choosing a root.
    ///
    /// Combine the vertex's initial value and its neighbors' contributions
    /// in outgoing order using an associative operation. Both directions use
    /// the same representative from `edges()`. Use symmetric link costs.
    /// - Complexity: O(V) expected time and space for constant-time operations.
    @inlinable
    public func rerootedValues<Value>(
        initial: (VertexDescriptor) throws -> Value,
        combining combine: (Value, Value) throws -> Value,
        across transfer: (Value, EdgeDescriptor) throws -> Value
    ) rethrows -> [VertexDescriptor: Value] {
        try index.rerootedValues(initial: initial, combining: combine, across: transfer)
    }

    /// The greatest distance in hops from each vertex to any other vertex.
    /// Read the radius and diameter from the same result.
    /// - Complexity: O(V) expected time and space.
    @inlinable
    public func eccentricities() -> Eccentricities<VertexDescriptor, Int> {
        index.undirectedEccentricities()
    }
}

extension Forest where Self: UndirectedIncidenceGraph & VertexListGraph, VertexDescriptor: Hashable {
    @inlinable
    func componentValues<Value>(
        _ evaluate: (IndexedRootedTree<Self>) throws -> [VertexDescriptor: Value]
    ) rethrows -> [VertexDescriptor: Value] {
        guard exposesBothIncidences, let components = rootedForest() else { return [:] }
        var values: [VertexDescriptor: Value] = [:]
        values.reserveCapacity(components.vertexCount)
        for component in components.trees {
            guard !hasRunOut else { return [:] }
            let result = try evaluate(component)
            guard result.count == component.vertexCount else { return [:] }
            for (vertex, value) in result {
                guard !hasRunOut else { return [:] }
                values.updateValue(value, forKey: vertex)
            }
        }
        return hasRunOut ? [:] : values
    }

    /// Sums hop distances within each undirected component, including zero for an isolate.
    /// Requires both incidences of every link. A one-way filter or a sum that
    /// exceeds the fixed-width count type gives an empty result for the whole forest.
    /// - Complexity: O(V) expected time and space for fixed-width counts.
    @inlinable
    public func distanceSums<Count: BinaryInteger>(as type: Count.Type = Int.self) -> [VertexDescriptor: Count] {
        componentValues { $0.distanceSums(as: type) }
    }

    /// Computes an aggregate around each vertex of an undirected forest.
    ///
    /// Each component uses its first vertex for the initial traversal. Combine
    /// the vertex's own value, then its parent contribution if present, then
    /// its children in traversal order. Use an associative operation and
    /// symmetric costs. Both passes use the parent-to-child incidence.
    /// Requires both incidences of every link. A one-way filter gives an empty result.
    /// - Complexity: O(V) expected time and space for constant-time operations.
    @inlinable
    public func rerootedValues<Value>(
        initial: (VertexDescriptor) throws -> Value,
        combining combine: (Value, Value) throws -> Value,
        across transfer: (Value, EdgeDescriptor) throws -> Value
    ) rethrows -> [VertexDescriptor: Value] {
        try componentValues { try $0.rerootedValues(initial: initial, combining: combine, across: transfer) }
    }
}

extension Tree where Self: UndirectedIncidenceGraph & VertexListGraph, VertexDescriptor: Hashable {
    /// Returns hop eccentricities, radius and diameter for a symmetric tree.
    /// A one-way filter gives an incomplete result with no values.
    /// - Complexity: O(V) expected time and space.
    @inlinable
    public func eccentricities() -> Eccentricities<VertexDescriptor, Int> {
        let hops = rerootedValues(initial: { _ in 0 }, combining: max, across: { hops, _ in hops + 1 })
        // A tree always contains at least one vertex.
        return Eccentricities(values: hops.mapValues(Cost.finite), isComplete: !hops.isEmpty)
    }
}

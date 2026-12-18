extension TopologicallyOrderedGraph {
    /// Sends each vertex's final value along its outgoing edges in topological order.
    ///
    /// Seed `labels` before the call. For every edge from u to v, extend u's label
    /// along that edge and combine the contribution with the current value at v.
    /// Each parallel edge contributes separately. The order of contributions is
    /// the supplied topological order followed by each row's incidence order.
    ///
    /// Each vertex needs a distinct slot. Vertices without predecessors keep their seeds.
    /// If either closure throws or the task cancels a cancellable view, completed
    /// writes remain visible. Cancellation during a read or a closure stops the
    /// pass before it writes the interrupted contribution.
    ///
    /// - Returns: False if a cancellable view stopped or an edge had no destination.
    ///   In that case the map can contain partial results.
    /// - Complexity: O(V + E) time for constant-time operations and O(1) additional
    ///   storage, excluding the map, graph iteration and values created by the closures.
    @inlinable
    @discardableResult
    public func propagate<Map: MutablePropertyMap>(
        storingIn labels: inout Map,
        along extend: (Map.Value, EdgeDescriptor) throws -> Map.Value,
        combining combine: (Map.Value, Map.Value) throws -> Map.Value
    ) rethrows -> Bool where Map.Key == VertexDescriptor {
        let cancellation = GraphCancellation(Self.self)
        return try topologicalPass(
            in: &labels,
            label: { map, vertex in .some(map[vertex]) },
            send: { map, value, edge, next in
                let contribution = try extend(value, edge)
                guard !cancellation.hasRunOut else { return false }
                let current = map[next]
                guard !cancellation.hasRunOut else { return false }
                let combined = try combine(current, contribution)
                guard !cancellation.hasRunOut else { return false }
                map[next] = combined
                return true
            }
        )
    }
}

extension TopologicallyOrderedGraph where VertexDescriptor: Hashable {
    /// Builds a label for every vertex, then propagates labels in topological order.
    ///
    /// `initial` is evaluated once per vertex before the first edge. Each destination
    /// combines its current label with the extended source label, once per incidence.
    /// Use `propagate(storingIn:along:combining:)` to provide your own property map.
    ///
    /// - Returns: The complete dictionary including isolates, or nil if a cancellable
    ///   view stopped or an edge had no destination. Errors from the closures propagate.
    /// - Complexity: O(V + E) expected time and O(V) space for constant-time operations
    ///   on fixed-size labels.
    @inlinable
    public func propagated<Label>(
        initial: (VertexDescriptor) throws -> Label,
        along extend: (Label, EdgeDescriptor) throws -> Label,
        combining combine: (Label, Label) throws -> Label
    ) rethrows -> [VertexDescriptor: Label]? {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return nil }
        let order = topologicalOrder
        var labels: [VertexDescriptor: Label] = [:]
        // A filtered order can run a predicate for every vertex just to count it.
        // Keep cancellable views incremental even when their full size is known.
        if !cancellation.enabled, let indexed = order as? any RandomAccessCollection {
            labels.reserveCapacity(indexed.count)
        }
        for vertex in cancellation.elements(order) {
            let seed = try initial(vertex)
            guard !cancellation.hasRunOut else { return nil }
            labels.updateValue(seed, forKey: vertex)
        }
        let complete = try topologicalPass(
            in: &labels,
            label: { $0[$1] },
            send: { map, value, edge, next in
                guard let current = map[next], !cancellation.hasRunOut else { return false }
                let contribution = try extend(value, edge)
                guard !cancellation.hasRunOut else { return false }
                let combined = try combine(current, contribution)
                guard !cancellation.hasRunOut else { return false }
                map.updateValue(combined, forKey: next)
                return true
            }
        )
        return complete ? labels : nil
    }
}

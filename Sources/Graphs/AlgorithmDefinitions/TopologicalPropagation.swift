extension TopologicallyOrderedGraph {
    /// Sends each vertex's final value along its outgoing edges in topological order.
    ///
    /// Seed `labels` before the call. For every edge from u to v, extend u's label
    /// along that edge and combine the contribution with the current value at v.
    /// Each parallel edge contributes separately. The order of contributions is
    /// the supplied topological order followed by each row's incidence order.
    ///
    /// Each vertex needs a distinct slot. Vertices without predecessors keep their seeds.
    /// If either closure throws, earlier updates remain visible in the map.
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
        try topologicalPass(
            in: &labels,
            label: { map, vertex in .some(map[vertex]) },
            send: { map, value, edge, next in
                let contribution = try extend(value, edge)
                guard !hasRunOut else { return false }
                map[next] = try combine(map[next], contribution)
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
        guard !hasRunOut else { return nil }
        var labels: [VertexDescriptor: Label] = [:]
        for vertex in topologicalOrder {
            guard !hasRunOut else { return nil }
            labels.updateValue(try initial(vertex), forKey: vertex)
        }
        let complete = try topologicalPass(
            in: &labels,
            label: { $0[$1] },
            send: { map, value, edge, next in
                guard let current = map[next] else { return false }
                let contribution = try extend(value, edge)
                guard !hasRunOut else { return false }
                map.updateValue(try combine(current, contribution), forKey: next)
                return true
            }
        )
        return complete ? labels : nil
    }
}

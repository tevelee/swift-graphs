#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Groups the vertices into generations that can each be processed in parallel.
        ///
        /// Every vertex belongs to the earliest generation that comes after all of its predecessors, so
        /// the number of generations is the length of the longest chain. When edges point from a module to
        /// what it depends on, reverse the graph to build dependencies first.
        ///
        /// ```swift
        /// for batch in modules.reversed().topologicalGenerations() ?? [] {
        ///     buildConcurrently(batch)
        /// }
        /// ```
        ///
        /// - Returns: The generations in order, each in vertex order, or `nil` when the graph has a cycle.
        /// - Complexity: O(V + E).
        @inlinable
        public func topologicalGenerations() -> [[VertexDescriptor]]? {
            let order = topologicalSort(using: .kahn())
            guard order.isValid else { return nil }

            var generation: [VertexDescriptor: Int] = [:]
            var count = 0
            for vertex in order.sortedVertices {
                let current = generation[vertex, default: 0]
                count = max(count, current + 1)
                for successor in successors(of: vertex) {
                    generation[successor] = max(generation[successor, default: 0], current + 1)
                }
            }

            var generations = [[VertexDescriptor]](repeating: [], count: count)
            for vertex in vertices() { generations[generation[vertex, default: 0]].append(vertex) }
            return generations
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// The earliest parallel batches of a directed graph or a cycle that prevents scheduling.
    public enum TopologicalGenerationsResult<Vertex> {
        /// Every vertex in its earliest possible generation, in vertex order within each batch.
        case generations([[Vertex]])
        /// Vertices of one blocking cycle. The last vertex points back to the first.
        case cycle([Vertex])
    }

    extension TopologicalGenerationsResult: Equatable where Vertex: Equatable {}
    extension TopologicalGenerationsResult: Sendable where Vertex: Sendable {}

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
            guard case .generations(let batches) = topologicalGenerationsResult() else { return nil }
            return batches
        }

        /// Groups vertices for parallel processing or reports the cycle found by the same topological sort.
        ///
        /// An empty graph succeeds with no generations. The cycle omits the repeated closing vertex.
        /// Use `findCycle()` when you need the exact edges of a closed path.
        /// - Complexity: O(V + E).
        @inlinable
        public func topologicalGenerationsResult() -> TopologicalGenerationsResult<VertexDescriptor> {
            let order = topologicalSort(using: .kahn())
            guard order.isValid else { return .cycle(order.cycleVertices) }

            var generation = DictionaryPropertyMap<VertexDescriptor, Int>(defaultValue: 0)
            var count = 0
            for vertex in order.sortedVertices {
                let current = generation[vertex]
                count = max(count, current + 1)
                for successor in successors(of: vertex) {
                    generation[successor] = max(generation[successor], current + 1)
                }
            }

            var generations = [[VertexDescriptor]](repeating: [], count: count)
            for vertex in vertices() { generations[generation[vertex]].append(vertex) }
            return .generations(generations)
        }
    }
#endif

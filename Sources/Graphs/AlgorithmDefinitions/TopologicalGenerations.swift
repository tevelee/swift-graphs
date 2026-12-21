/// The earliest parallel batches of a directed graph or a cycle that prevents scheduling.
public enum TopologicalGenerationsResult<Vertex> {
    /// Every vertex in its earliest possible generation, in vertex order within each batch.
    case generations([[Vertex]])
    /// Vertices of one blocking cycle. The last vertex points back to the first.
    case cycle([Vertex])
}

extension TopologicalGenerationsResult: Equatable where Vertex: Equatable {}
extension TopologicalGenerationsResult: Sendable where Vertex: Sendable {}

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
            topologicalGenerations(using: .kahn())
        }

        /// Groups vertices in their earliest generation using the chosen sort.
        @inlinable
        public func topologicalGenerations(using algorithm: some TopologicalSortAlgorithm<Self>) -> [[VertexDescriptor]]? {
            topologicalSort(using: algorithm).generations(in: self)
        }
    }

    extension TopologicalSortResult {
        /// Groups this order using its original, unchanged graph. A cyclic order returns nil.
        @inlinable
        public func generations<G: IncidenceGraph & VertexListGraph>(in graph: G) -> [[Vertex]]? where G.VertexDescriptor == Vertex {
            guard case .generations(let batches) = generationsResult(in: graph) else { return nil }
            return batches
        }

        /// Reuses the cycle witness or generation information saved by the built-in sorts.
        /// DFS and both Kahn orders preserve the original vertex order without rereading the graph.
        /// Other valid orders determine earliest generations with one pass over the edges.
        @inlinable
        public func generationsResult<G: IncidenceGraph & VertexListGraph>(in graph: G) -> TopologicalGenerationsResult<Vertex>
        where G.VertexDescriptor == Vertex {
            guard isValid else { return .cycle(cycleVertices) }
            var generation = DictionaryPropertyMap<Vertex, Int>(defaultValue: 0)
            var count = 0
            switch generationPlan {
                case .levels(let vertices, let levels):
                    var batches = [[Vertex]](repeating: [], count: (levels.max() ?? -1) + 1)
                    for (vertex, level) in zip(vertices, levels) { batches[level].append(vertex) }
                    return .generations(batches)
                case .fifo(let vertices, let ends):
                    var start = 0
                    for (level, end) in ends.enumerated() {
                        for vertex in sortedVertices[start ..< end] { generation[vertex] = level }
                        start = end
                    }
                    var batches = [[Vertex]](repeating: [], count: ends.count)
                    for vertex in vertices { batches[generation[vertex]].append(vertex) }
                    return .generations(batches)
                case nil:
                    for vertex in sortedVertices {
                        let current = generation[vertex]
                        count = max(count, current + 1)
                        for successor in graph.successors(of: vertex) {
                            generation[successor] = max(generation[successor], current + 1)
                        }
                    }
            }
            var generations = [[Vertex]](repeating: [], count: count)
            for vertex in graph.vertices() { generations[generation[vertex]].append(vertex) }
            return .generations(generations)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Yields ready batches in vertex order after a scan of all edges for in-degrees.
        /// The first batch and singleton batches need no sorting. The first later batch
        /// with multiple vertices builds a reusable O(V) position index. Sorting each
        /// such batch of size k takes O(k log k) time.
        /// A cycle leaves a partial schedule. Exhaustion reports a remaining cycle to observers.
        /// Use `topologicalGenerations()` to validate the entire graph before executing any work.
        @inlinable public func readyGenerations() -> AlgorithmResults<[VertexDescriptor], Kahn<Self>.Event> {
            Kahn<Self>().readyGenerations(in: self)
        }
    }
#endif

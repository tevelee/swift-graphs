/// The earliest parallel batches of a directed graph or a cycle that prevents scheduling.
public enum TopologicalGenerationsResult<Vertex> {
    /// Every vertex in its earliest possible generation, in vertex order within each batch.
    case generations([[Vertex]])
    /// Vertices of one blocking cycle. The last vertex points back to the first.
    case cycle([Vertex])
}

extension TopologicalGenerationsResult: Equatable where Vertex: Equatable {}
extension TopologicalGenerationsResult: Hashable where Vertex: Hashable {}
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
        /// - Returns: The generations in order, each in order of first appearance, or `nil` for a cycle or interrupted computation.
        /// - Complexity: O(V + E).
        @inlinable
        public func topologicalGenerations() -> [[VertexDescriptor]]? {
            topologicalGenerations(using: .kahn())
        }

        /// Groups vertices in their earliest generation using the chosen sort.
        @inlinable
        public func topologicalGenerations(using algorithm: some TopologicalSortAlgorithm<Self>) -> [[VertexDescriptor]]? {
            guard !hasRunOut else { return nil }
            return topologicalSort(using: algorithm).generations(in: self)
        }
    }

    extension TopologicalSortResult {
        /// Groups this order using its original, unchanged graph. A cycle or interrupted computation returns nil.
        @inlinable
        public func generations<G: IncidenceGraph & VertexListGraph>(in graph: G) -> [[Vertex]]? where G.VertexDescriptor == Vertex {
            guard case .generations(let batches) = generationsResult(in: graph), !graph.hasRunOut else { return nil }
            return batches
        }

        /// Reuses the cycle witness or generation information saved by the built-in sorts.
        /// DFS and both Kahn orders preserve the original vertex order without rereading the graph.
        /// Other valid orders determine earliest generations with one pass over the edges.
        /// If grouping is interrupted inside `withTaskCancellation`, the batches are
        /// discarded and the enclosing call throws `CancellationError`.
        @inlinable
        public func generationsResult<G: IncidenceGraph & VertexListGraph>(in graph: G) -> TopologicalGenerationsResult<Vertex>
        where G.VertexDescriptor == Vertex {
            guard isValid else { return .cycle(cycleVertices) }
            let cancellation = GraphCancellation(G.self)
            guard !cancellation.hasRunOut else { return .generations([]) }
            switch generationPlan {
                case .levels(let vertices, let levels):
                    let highest = cancellation.enabled ? cancellation.elements(levels).max() : levels.max()
                    guard !cancellation.hasRunOut else { return .generations([]) }
                    var batches = [[Vertex]](repeating: [], count: (highest ?? -1) + 1)
                    cancellation.forEach(zip(vertices, levels)) { vertex, level in batches[level].append(vertex) }
                    return .generations(cancellation.hasRunOut ? [] : batches)
                case .fifo(let vertices, let ends):
                    return .generations(fifoGenerations(vertices: vertices, ends: ends, cancellation: cancellation))
                case nil:
                    var generation = DictionaryPropertyMap<Vertex, Int>(
                        Dictionary(minimumCapacity: cancellation.enabled ? sortedVertices.count : 0),
                        defaultValue: 0
                    )
                    var count = 0
                    cancellation.forEach(sortedVertices) { vertex in
                        guard let current = cancellation.checkedRead(generation[vertex]) else { return }
                        count = max(count, current + 1)
                        graph.forEachDestination(from: vertex, cancellation: cancellation) { _, successor in
                            guard let previous = cancellation.checkedRead(generation[successor]) else { return }
                            generation[successor] = max(previous, current + 1)
                        }
                    }
                    guard !cancellation.hasRunOut else { return .generations([]) }
                    var generations = [[Vertex]](repeating: [], count: count)
                    cancellation.forEach(graph.vertexIndex().descriptors) { generations[generation[$0]].append($0) }
                    return .generations(cancellation.hasRunOut ? [] : generations)
            }
        }

        @inlinable
        func fifoGenerations(vertices: [Vertex], ends: [Int], cancellation: GraphCancellation) -> [[Vertex]] {
            guard let first = ends.first else { return [] }
            if ends.count == 1 { return [vertices] }

            // If the queue is already in listing order, its boundaries suffice.
            let inOrder = cancellation.enabled ? cancellation.elements(sortedVertices).elementsEqual(vertices) : sortedVertices == vertices
            guard !cancellation.hasRunOut else { return [] }
            if inOrder {
                var batches: [[Vertex]] = []
                batches.reserveCapacity(ends.count)
                var start = 0
                for end in ends {
                    batches.append(cancellation.collected(vertices[start ..< end]))
                    guard !cancellation.hasRunOut else { return [] }
                    start = end
                }
                return batches
            }

            // Use the widest batch as the default. Only vertices in other
            // batches need entries to recover their level in listing order.
            var widest = 0
            var width = first
            for level in 1 ..< ends.count {
                guard !cancellation.hasRunOut else { return [] }
                let size = ends[level] - ends[level - 1]
                if size > width {
                    widest = level
                    width = size
                }
            }
            var generation = DictionaryPropertyMap<Vertex, Int>(
                Dictionary(minimumCapacity: vertices.count - width),
                defaultValue: widest
            )
            var batches = [[Vertex]](repeating: [], count: ends.count)
            var start = 0
            for (level, end) in ends.enumerated() {
                if level != widest {
                    cancellation.forEach(sortedVertices[start ..< end]) { generation[$0] = level }
                    guard !cancellation.hasRunOut else { return [] }
                }
                batches[level].reserveCapacity(end - start)
                start = end
            }
            cancellation.forEach(vertices) { batches[generation[$0]].append($0) }
            return cancellation.hasRunOut ? [] : batches
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        /// Yields one ready batch at a time in vertex order using Kahn’s algorithm.
        /// The first request scans all edges to count incoming edges.
        /// The first batch and singleton batches need no sorting. The first later batch
        /// with multiple vertices builds a reusable O(V) position index. Sorting each
        /// such batch of size k takes O(k log k) time.
        /// A cycle leaves a partial schedule. Exhaustion reports a remaining cycle to observers.
        /// Use `graph.topologicalGenerations()` to validate the entire graph before executing any work.
        @inlinable public func topologicalGenerations() -> LazyAlgorithmResults<[Base.VertexDescriptor], Kahn<Base>.Event> {
            .init(Kahn<Base>().readyGenerations(in: graph))
        }
    }
#endif

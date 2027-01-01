/// The earliest parallel batches of a directed graph or the reason scheduling failed.
public enum TopologicalGenerationsResult<Vertex> {
    /// Every vertex in its earliest possible generation, in vertex order within each batch.
    case generations([[Vertex]])
    /// Vertices of one blocking cycle. The last vertex points back to the first.
    case cycle([Vertex])
    /// The supplied order omits, repeats or adds vertices, contradicts an edge, or reports success with a cycle witness.
    case invalidOrder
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
        /// Returns nil for a cycle, an invalid order or cancellation.
        @inlinable
        public func topologicalGenerations(using algorithm: some TopologicalSortAlgorithm<Self>) -> [[VertexDescriptor]]? {
            guard !hasRunOut else { return nil }
            return topologicalSort(using: algorithm).generations(in: self)
        }
    }

    // A supplied order has no saved plan. Validate it as we consume each row
    // so callers can use a graph with a single-pass listing and outgoing rows.
    @usableFromInline
    struct TopologicalOrderScan<Vertex: Hashable> {
        @usableFromInline let index: DescriptorIndex<Vertex>
        @usableFromInline var scheduled: VertexListing
        @usableFromInline let cancellation: GraphCancellation

        @inlinable
        init?<G: VertexListGraph>(_ graph: G, count: Int) where G.VertexDescriptor == Vertex {
            let cancellation = GraphCancellation(G.self)
            let index = graph.vertexIndex()
            guard !cancellation.hasRunOut, index.descriptors.count == count else { return nil }
            self.index = index
            scheduled = VertexListing(count: count)
            self.cancellation = cancellation
        }

        // Every vertex must appear exactly once. An edge to a scheduled vertex
        // (including the current one) contradicts the supplied order.
        @inlinable
        mutating func scan<G: IncidenceGraph & VertexListGraph>(
            from vertex: Vertex,
            in graph: G,
            _ visit: (Int, G.EdgeDescriptor, Vertex, Int) -> Void
        ) -> Bool where G.VertexDescriptor == Vertex {
            guard !cancellation.hasRunOut, let start = index[vertex], !cancellation.hasRunOut, scheduled.record(start) else { return false }
            for edge in cancellation.elements(graph.outgoingEdges(of: vertex)) {
                guard let target = graph.verifiedDestination(of: edge, from: vertex, cancellation: cancellation),
                    !cancellation.hasRunOut, let end = index[target], !cancellation.hasRunOut, !scheduled.seen[end]
                else { return false }
                visit(start, edge, target, end)
            }
            return !cancellation.hasRunOut
        }
    }

    extension TopologicalSortResult {
        /// Groups this order using its original, unchanged graph. A cycle, invalid order or interrupted computation returns nil.
        @inlinable
        public func generations<G: IncidenceGraph & VertexListGraph>(in graph: G) -> [[Vertex]]? where G.VertexDescriptor == Vertex {
            guard case .generations(let batches) = generationsResult(in: graph), !graph.hasRunOut else { return nil }
            return batches
        }

        /// Reuses the cycle witness or generation information saved by the built-in sorts.
        /// DFS and both Kahn orders preserve the original vertex order without rereading the graph.
        /// For a caller-supplied order, the graph must still list its vertices and outgoing edges.
        /// Each distinct vertex must appear once in the order and all edges must point forward.
        /// A single pass checks these conditions and computes the generations. A failed check
        /// returns `.invalidOrder` without claiming that the graph has a cycle.
        /// If grouping is interrupted inside `withTaskCancellation`, the batches are
        /// discarded and the enclosing call throws `CancellationError`.
        @inlinable
        public func generationsResult<G: IncidenceGraph & VertexListGraph>(in graph: G) -> TopologicalGenerationsResult<Vertex>
        where G.VertexDescriptor == Vertex {
            if hasCycle { return .cycle(cycleVertices) }
            guard cycleVertices.isEmpty else { return .invalidOrder }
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
                    let batches = checkedGenerations(in: graph, cancellation: cancellation)
                    guard !cancellation.hasRunOut else { return .generations([]) }
                    guard let batches else { return .invalidOrder }
                    return .generations(batches)
            }
        }

        // Verify while assigning levels. A separate verification pass could consume
        // the only vertex listing and outgoing rows available to this query.
        @inlinable
        func checkedGenerations<G: IncidenceGraph & VertexListGraph>(
            in graph: G,
            cancellation: GraphCancellation
        ) -> [[Vertex]]? where G.VertexDescriptor == Vertex {
            guard var scan = TopologicalOrderScan<Vertex>(graph, count: sortedVertices.count) else { return nil }
            let vertices = scan.index.descriptors
            var levels = Array(repeating: 0, count: vertices.count)
            var count = vertices.isEmpty ? 0 : 1
            for vertex in sortedVertices {
                let valid = scan.scan(from: vertex, in: graph) { start, _, _, end in
                    let next = levels[start] + 1
                    levels[end] = max(levels[end], next)
                    count = max(count, next + 1)
                }
                guard valid else { return nil }
            }

            var batches = [[Vertex]](repeating: [], count: count)
            cancellation.forEach(zip(vertices, levels)) { vertex, level in batches[level].append(vertex) }
            return batches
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

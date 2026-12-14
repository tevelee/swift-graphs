#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Hides every edge that is implied by a longer route between the same vertices.
        ///
        /// The view has the fewest edges that keep every vertex reachable from the same vertices as before. Use it to
        /// simplify a drawing, or to find dependencies that are declared although another one already brings them in.
        ///
        /// ```swift
        /// if let essential = modules.transitiveReduction() {
        ///     let redundant = modules.edges().filter { essential.destination(of: $0) == nil }
        /// }
        /// ```
        ///
        /// Of several parallel edges, the first one listed stays. Parallel edges with equal descriptors, as in an
        /// ``InlineGraph`` with repeated edges, cannot be told apart and stay together.
        ///
        /// - Returns: A filtered view of this graph, or `nil` when the graph has a cycle. Reduce its ``condensation()`` instead.
        /// - Complexity: O(V × (V + E)) in the worst case.
        @inlinable
        public func transitiveReduction() -> FilteredGraphView<Self>? {
            transitiveReduction(using: .kahn())
        }

        /// Reduces a directed acyclic graph using the chosen topological sort.
        @inlinable
        public func transitiveReduction(using algorithm: some TopologicalSortAlgorithm<Self>) -> FilteredGraphView<Self>? {
            topologicalSort(using: algorithm).transitiveReduction(in: self)
        }

        @inlinable
        func reduced(using order: TopologicalSortResult<VertexDescriptor>) -> FilteredGraphView<Self>? {
            guard order.isValid else { return nil }
            let ordering = VertexOrdering(orderedVertices: order.sortedVertices)

            var implied: Set<EdgeDescriptor> = []
            for vertex in order.sortedVertices {
                // Nearer successors first, so a route to a successor is known before its direct edge is considered.
                let edges = outgoingEdges(of: vertex).enumerated().compactMap { offset, edge in
                    destination(of: edge).map { (edge: edge, destination: $0, rank: (ordering.position(of: $0) ?? 0, offset)) }
                }
                .sorted { $0.rank < $1.rank }
                guard edges.count > 1, let furthest = edges.last?.rank.0 else { continue }

                var reached: Set<VertexDescriptor> = []
                var kept = SparsePropertyMap<VertexDescriptor, EdgeDescriptor>()
                for (edge, destination, rank) in edges {
                    guard reached.insert(destination).inserted else {
                        if kept[destination] != edge { implied.insert(edge) }
                        continue
                    }
                    kept[destination] = edge
                    guard rank.0 < furthest else { continue }
                    expandReachability(from: [destination], into: &reached) { (ordering.position(of: $0) ?? 0) <= furthest }
                }
            }
            return filterEdges { !implied.contains($0) }
        }
    }

    extension TopologicalSortResult {
        /// Uses this order to remove implied edges from its original, unchanged graph.
        @inlinable
        public func transitiveReduction<G: IncidenceGraph & VertexListGraph>(in graph: G) -> FilteredGraphView<G>?
        where G.VertexDescriptor == Vertex, G.EdgeDescriptor: Hashable {
            graph.reduced(using: self)
        }
    }
#endif

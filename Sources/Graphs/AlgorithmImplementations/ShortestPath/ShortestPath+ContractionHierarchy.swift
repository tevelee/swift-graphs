#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    extension IncidenceGraph
    where Self: BidirectionalGraph & VertexListGraph, VertexDescriptor: Hashable {

        /// Preprocesses this graph into a `ContractionHierarchy` for fast repeated shortest-path queries.
        ///
        /// Call this once, then use the returned hierarchy for many queries.
        ///
        /// - Parameters:
        ///   - weight: Nonnegative cost evaluated once per outgoing incidence except self-loops.
        ///   - vertexRank: Optional rank evaluated once per vertex. When `nil`, the edge-difference
        ///     heuristic determines order. When provided, vertices are contracted in ascending rank order.
        /// - Returns: A `ContractionHierarchy` ready for `shortestPath(from:to:)` queries.
        @inlinable
        public func contractionHierarchy<EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Self, EdgeWeight>,
            vertexRank: ((VertexDescriptor) -> Int)? = nil
        ) -> ContractionHierarchy<Self, EdgeWeight> {
            ContractionHierarchy.prepare(graph: self, weight: weight, vertexRank: vertexRank)
        }
    }

#endif

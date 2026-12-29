#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    extension IncidenceGraph
    where Self: VertexListGraph, VertexDescriptor: Hashable {

        /// Preprocesses this graph into a `ContractionHierarchy` for fast repeated shortest-path queries.
        ///
        /// Preparation builds both search directions from the vertex list and outgoing edges.
        /// Each distinct vertex's outgoing row is read once. Queries reuse the captured edges and costs.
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

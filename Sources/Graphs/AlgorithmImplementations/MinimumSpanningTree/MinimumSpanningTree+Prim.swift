#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm {
        /// Spans every component with Prim using the supplied weights, including costs read from edge labels or records.
        /// Append `.startingAt(_:)` to select one component for a tree or an edge stream.
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Prim<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Spans every component using stored numeric weights. For labels or records, use `.prim(weight:)`.
        /// Append `.startingAt(_:)` to select one component for a tree or an edge stream.
        @_disfavoredOverload
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Prim<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable {
            .init(weight: .value)
        }
    }

    extension Prim: MinimumSpanningForestAlgorithm {}
#endif

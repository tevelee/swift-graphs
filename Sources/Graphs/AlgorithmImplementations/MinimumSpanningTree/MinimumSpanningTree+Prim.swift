#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm {
        /// Spans every component with Prim using the supplied weights, including costs read from edge labels or records.
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Prim<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Spans every component using stored numeric weights. For labels or records, use `.prim(weight:)`.
        @_disfavoredOverload
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Prim<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable {
            .init(weight: .value)
        }

        /// Spans only the start vertex’s component. For a forest, omit `startVertex` and use `.prim(weight:)`.
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>,
            startVertex: Graph.VertexDescriptor
        ) -> Self where Self == Prim<Graph, Weight>.Component, Graph.VertexDescriptor: Hashable {
            Prim(weight: weight).startingAt(startVertex)
        }

        /// Spans only the start vertex’s component using stored weights. For a forest, use `.prim()`.
        @_disfavoredOverload
        @inlinable
        public static func prim<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(startVertex: Graph.VertexDescriptor) -> Self
        where Self == Prim<Graph, Graph.Payload>.Component, Graph.VertexDescriptor: Hashable {
            Prim(weight: .value).startingAt(startVertex)
        }
    }

    extension Prim: MinimumSpanningForestAlgorithm {}
#endif
